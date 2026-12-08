package com.example.phishguard

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorMatrix
import android.graphics.ColorMatrixColorFilter
import android.graphics.Paint
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.os.ext.SdkExtensions
import android.provider.MediaStore
import com.googlecode.tesseract.android.TessBaseAPI
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService

/**
 * FR-03 and FR-05 (PRD Amendment 008): choose a screenshot and read its text,
 * on this phone.
 *
 * - **pick**: opens the system photo picker, which needs no storage
 *   permission (the document picker on older Android). The chosen picture is
 *   read into memory by [ImageIntake]; no copy is written.
 * - **recognize**: reads the text with Tesseract, on [worker], never on the
 *   UI thread. Stopped after [TIMEOUT_MS]. Returns the text, each word with
 *   Tesseract's confidence, and the mean confidence. The text is returned as
 *   Tesseract produced it: nothing here corrects a word or a link.
 * - **cancel**: stops a reading in progress.
 *
 * Nothing here touches the network, and nothing is logged: not the picture,
 * not the text.
 */
class ScreenshotOcr(
    private val activity: Activity,
    messenger: BinaryMessenger,
    private val worker: ExecutorService,
) {
    private val channel = MethodChannel(messenger, CHANNEL)
    private val main = Handler(Looper.getMainLooper())

    private var pendingPick: MethodChannel.Result? = null
    private var busy = false

    /** Guards [running] against a stop racing the release of the engine. */
    private val engineLock = Any()
    private var running: TessBaseAPI? = null

    @Volatile private var cancelled = false

    @Volatile private var timedOut = false

    init {
        channel.setMethodCallHandler(::onCall)
    }

    /** Detaches the channel and stops any reading. */
    fun dispose() {
        channel.setMethodCallHandler(null)
        stopEngine()
        pendingPick = null
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            METHOD_PICK -> pick(result)
            METHOD_RECOGNIZE -> recognize(call, result)
            METHOD_CANCEL -> {
                cancelled = true
                stopEngine()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    // --- picking ---------------------------------------------------------

    private fun pick(result: MethodChannel.Result) {
        if (pendingPick != null) {
            result.success(mapOf("status" to "busy"))
            return
        }
        val intent = if (photoPickerAvailable()) {
            Intent(MediaStore.ACTION_PICK_IMAGES).setType("image/*")
        } else {
            Intent(Intent.ACTION_OPEN_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE)
                .setType("image/*")
                .putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/png", "image/jpeg"))
        }
        try {
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, REQUEST_PICK)
            pendingPick = result
        } catch (e: ActivityNotFoundException) {
            result.success(mapOf("status" to "refused", "reason" to "no_picker"))
        }
    }

    /** Called from the activity; returns true when the result was ours. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_PICK) {
            return false
        }
        val result = pendingPick ?: return true
        pendingPick = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(mapOf("status" to "cancelled"))
            return true
        }
        val resolver = activity.contentResolver
        worker.execute {
            val outcome = ImageIntake.read(resolver, uri).toMap()
            main.post { result.success(outcome) }
        }
        return true
    }

    /**
     * The system photo picker exists from Android 13, and from Android 11 when
     * the system's SDK extension is at least 2. Earlier: the document picker.
     */
    private fun photoPickerAvailable(): Boolean = when {
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU -> true
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.R ->
            SdkExtensions.getExtensionVersion(Build.VERSION_CODES.R) >= 2
        else -> false
    }

    // --- reading ---------------------------------------------------------

    private fun recognize(call: MethodCall, result: MethodChannel.Result) {
        if (busy) {
            result.success(mapOf("status" to "failed", "reason" to "busy"))
            return
        }
        val bytes = call.argument<ByteArray>(KEY_BYTES)
        // A fixed order, whatever Dart sent: Hebrew first, as the main script.
        val requested = call.argument<List<String>>(KEY_LANGUAGES).orEmpty()
        val languages = LANGUAGES.filter { it in requested }
        if (bytes == null || languages.isEmpty()) {
            result.success(mapOf("status" to "failed", "reason" to "bad_request"))
            return
        }
        busy = true
        cancelled = false
        timedOut = false
        val timeout = Runnable {
            timedOut = true
            stopEngine()
        }
        main.postDelayed(timeout, TIMEOUT_MS)
        val context = activity.applicationContext
        worker.execute {
            val outcome = try {
                recognizeNow(context, bytes, languages)
            } catch (e: Exception) {
                failed("engine")
            } catch (e: OutOfMemoryError) {
                refused(ImageIntake.REASON_TOO_LARGE)
            }
            main.post {
                main.removeCallbacks(timeout)
                busy = false
                result.success(
                    when {
                        cancelled -> mapOf("status" to "cancelled")
                        timedOut -> mapOf("status" to "timeout")
                        else -> outcome
                    },
                )
            }
        }
    }

    private fun recognizeNow(
        context: android.content.Context,
        bytes: ByteArray,
        languages: List<String>,
    ): Map<String, Any?> {
        val checked = ImageIntake.check(bytes)
        if (checked is ImageIntake.Refused) {
            return checked.toMap()
        }
        val dataPath = TessData.ensure(context, languages) ?: return failed("engine_unavailable")
        val decoded = decode(bytes) ?: return refused(ImageIntake.REASON_DAMAGED)
        val prepared = prepare(decoded)
        val api = TessBaseAPI()
        synchronized(engineLock) { running = api }
        try {
            if (cancelled || timedOut) {
                return failed("stopped")
            }
            if (!api.init(dataPath, languages.joinToString("+"), TessBaseAPI.OEM_LSTM_ONLY)) {
                return failed("engine_unavailable")
            }
            api.setPageSegMode(TessBaseAPI.PageSegMode.PSM_AUTO)
            // Screenshots carry no usable resolution; this silences Tesseract's
            // guess and keeps its scaling predictable.
            api.setVariable("user_defined_dpi", "300")
            val started = SystemClock.elapsedRealtime()
            val first = readOnce(api, prepared.bitmap)
            if (cancelled || timedOut) {
                return failed("stopped")
            }
            var chosen = first
            var secondReading = false
            if (ARABIC in languages && prepared.bitmap.width >= SECOND_READING_MIN_WIDTH) {
                // The Arabic model can drop a whole line at some text sizes
                // (research.md, R-011-OCR-4), and which sizes is erratic. A
                // second reading at three quarters of the size, kept only if it
                // holds more confidently read text, makes a dropped line much
                // less likely; it is never a guarantee.
                val smaller = Bitmap.createScaledBitmap(
                    prepared.bitmap,
                    prepared.bitmap.width * 3 / 4,
                    prepared.bitmap.height * 3 / 4,
                    true,
                )
                try {
                    val second = readOnce(api, smaller)
                    if (cancelled || timedOut) {
                        return failed("stopped")
                    }
                    secondReading = true
                    if (second.weight > first.weight) {
                        chosen = second
                    }
                } finally {
                    smaller.recycle()
                }
            }
            return mapOf(
                "status" to "read",
                "text" to chosen.text,
                "words" to chosen.words,
                "meanConfidence" to chosen.meanConfidence,
                "durationMs" to (SystemClock.elapsedRealtime() - started),
                "inverted" to prepared.inverted,
                "upscaled" to prepared.upscaled,
                "secondReading" to secondReading,
                "keptSecondReading" to (chosen !== first),
                "languages" to languages,
            )
        } finally {
            synchronized(engineLock) {
                running = null
                api.recycle()
            }
            if (prepared.bitmap !== decoded) {
                prepared.bitmap.recycle()
            }
            decoded.recycle()
        }
    }

    private class Reading(
        val text: String,
        val words: List<Map<String, Any>>,
        val meanConfidence: Int,
    ) {
        /** Letters and digits in words read with some confidence. */
        val weight: Int = words.sumOf { word ->
            val confidence = word["confidence"] as Double
            if (confidence < WEIGHT_MIN_CONFIDENCE) {
                0
            } else {
                (word["text"] as String).count { it.isLetterOrDigit() }
            }
        }
    }

    private fun readOnce(api: TessBaseAPI, bitmap: Bitmap): Reading {
        api.setImage(bitmap)
        val text = api.getUTF8Text().orEmpty()
        return Reading(text, words(api), api.meanConfidence())
    }

    /** Each recognised word with Tesseract's confidence (0 to 100). */
    private fun words(api: TessBaseAPI): List<Map<String, Any>> {
        val iterator = api.getResultIterator() ?: return emptyList()
        val words = ArrayList<Map<String, Any>>()
        try {
            iterator.begin()
            do {
                val word = iterator.getUTF8Text(TessBaseAPI.PageIteratorLevel.RIL_WORD)
                if (!word.isNullOrBlank()) {
                    words += mapOf(
                        "text" to word,
                        "confidence" to iterator.confidence(TessBaseAPI.PageIteratorLevel.RIL_WORD)
                            .toDouble(),
                    )
                }
            } while (words.size < MAX_WORDS && iterator.next(TessBaseAPI.PageIteratorLevel.RIL_WORD))
        } finally {
            iterator.delete()
        }
        return words
    }

    private fun stopEngine() {
        synchronized(engineLock) { running?.stop() }
    }

    // --- image preparation -------------------------------------------------

    private class Prepared(val bitmap: Bitmap, val inverted: Boolean, val upscaled: Boolean)

    /** Decodes with Android's decoder, at most [MAX_SIDE] on the longer side. */
    private fun decode(bytes: ByteArray): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        var sample = 1
        while (maxOf(bounds.outWidth, bounds.outHeight) / sample > MAX_SIDE) {
            sample *= 2
        }
        val options = BitmapFactory.Options().apply {
            inSampleSize = sample
            inPreferredConfig = Bitmap.Config.ARGB_8888
        }
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
    }

    /**
     * Helps Tesseract with what screenshots do to text: transparency is put on
     * white, light text on a dark background (dark mode) is inverted, and
     * small pictures are enlarged twice, since Tesseract reads small text badly.
     * The text itself is not touched.
     */
    private fun prepare(source: Bitmap): Prepared {
        var bitmap = source
        if (bitmap.hasAlpha()) {
            bitmap = onWhite(bitmap)
        }
        val inverted = meanLuminance(bitmap) < DARK_LUMINANCE
        if (inverted) {
            bitmap = replace(bitmap, source, invert(bitmap))
        }
        val upscaled = bitmap.width < UPSCALE_BELOW_WIDTH &&
            bitmap.width * 2 <= MAX_SIDE && bitmap.height * 2 <= MAX_SIDE
        if (upscaled) {
            bitmap = replace(
                bitmap,
                source,
                Bitmap.createScaledBitmap(bitmap, bitmap.width * 2, bitmap.height * 2, true),
            )
        }
        if (bitmap.config != Bitmap.Config.ARGB_8888) {
            bitmap = replace(bitmap, source, bitmap.copy(Bitmap.Config.ARGB_8888, false))
        }
        return Prepared(bitmap, inverted, upscaled)
    }

    /** Recycles [old] unless it is the decoded original, and returns [next]. */
    private fun replace(old: Bitmap, original: Bitmap, next: Bitmap): Bitmap {
        if (old !== original && old !== next) {
            old.recycle()
        }
        return next
    }

    private fun onWhite(source: Bitmap): Bitmap {
        val out = Bitmap.createBitmap(source.width, source.height, Bitmap.Config.ARGB_8888)
        Canvas(out).apply {
            drawColor(Color.WHITE)
            drawBitmap(source, 0f, 0f, null)
        }
        return out
    }

    private fun invert(source: Bitmap): Bitmap {
        val out = Bitmap.createBitmap(source.width, source.height, Bitmap.Config.ARGB_8888)
        val negative = ColorMatrix(
            floatArrayOf(
                -1f, 0f, 0f, 0f, 255f,
                0f, -1f, 0f, 0f, 255f,
                0f, 0f, -1f, 0f, 255f,
                0f, 0f, 0f, 1f, 0f,
            ),
        )
        val paint = Paint().apply { colorFilter = ColorMatrixColorFilter(negative) }
        Canvas(out).drawBitmap(source, 0f, 0f, paint)
        return out
    }

    /** The mean luminance (0 to 1) of a grid of up to 100 by 100 samples. */
    private fun meanLuminance(bitmap: Bitmap): Double {
        val stepX = maxOf(1, bitmap.width / 100)
        val stepY = maxOf(1, bitmap.height / 100)
        var sum = 0.0
        var count = 0
        var y = 0
        while (y < bitmap.height) {
            var x = 0
            while (x < bitmap.width) {
                val pixel = bitmap.getPixel(x, y)
                sum += (0.299 * Color.red(pixel) + 0.587 * Color.green(pixel) +
                    0.114 * Color.blue(pixel)) / 255.0
                count += 1
                x += stepX
            }
            y += stepY
        }
        return if (count == 0) 1.0 else sum / count
    }

    private fun failed(reason: String) = mapOf("status" to "failed", "reason" to reason)

    private fun refused(reason: String) = mapOf("status" to "refused", "reason" to reason)

    companion object {
        const val CHANNEL = "phishguard/screenshot"
        const val METHOD_PICK = "pick"
        const val METHOD_RECOGNIZE = "recognize"
        const val METHOD_CANCEL = "cancel"
        const val KEY_BYTES = "bytes"
        const val KEY_LANGUAGES = "languages"

        /** The models bundled, in the order Tesseract is given them. */
        val LANGUAGES = listOf("heb", "ara", "eng")

        /** NFR-02: one attempt stops after 30 s. */
        const val TIMEOUT_MS = 30_000L

        const val REQUEST_PICK = 0x5C01
        const val MAX_SIDE = 4096
        const val UPSCALE_BELOW_WIDTH = 1000
        const val DARK_LUMINANCE = 0.45
        const val MAX_WORDS = 3000
        const val ARABIC = "ara"

        /** Below this width a second, smaller reading would make text too small. */
        const val SECOND_READING_MIN_WIDTH = 800

        /** Words read with less confidence do not count towards a reading's weight. */
        const val WEIGHT_MIN_CONFIDENCE = 50.0
    }
}
