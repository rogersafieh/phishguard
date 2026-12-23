package com.example.phishguard

import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Hosts the Flutter engine and hands it text the user shared into the app.
 *
 * FR-23: PhishGuard is a share *destination*. It reads nothing on its own — no
 * SMS, no notifications, no clipboard, and it requests no permission for any of
 * this. The only text that ever reaches Dart from here is text the user both
 * selected and deliberately sent to this app.
 *
 * Two delivery paths, because the timing differs:
 *
 *  - **Cold launch** — the intent is already on the activity when
 *    [configureFlutterEngine] runs, which is before Dart has registered a
 *    method-call handler. The payload is parked and Dart pulls it with
 *    [METHOD_TAKE_PENDING] during startup.
 *  - **Warm launch** — [onNewIntent] fires while Dart is alive, so the payload
 *    is pushed with [METHOD_ON_SHARED]. It stays parked until Dart acknowledges,
 *    so a push that lands during a hot restart is not lost.
 *
 * Both carry a monotonic `id`; Dart ignores an id it has already handled, so the
 * pull and the push cannot deliver the same share twice (FR-23.5).
 *
 * Nothing here logs the text (NFR-07).
 *
 * It also opens an organisation's official site for FR-30 (Feature 009) on the
 * channel [OFFICIAL_SITE_CHANNEL]. Dart passes a destination **id**, never an
 * address: [OFFICIAL_SITES] is this side's own list, so an address from a
 * message can never be opened from here, and nothing is appended to the
 * listed one. Until gate G-009-R it works only in a debuggable build, which
 * mirrors the Dart gate (`kReleaseMode`).
 *
 * Feature 011 (PRD Amendment 008):
 *
 *  - **A screenshot shared into the app** (`ACTION_SEND`, `image/png` or
 *    `image/jpeg`) is read into memory by [ImageIntake] on [worker] and handed
 *    to Dart through the same once-only parking as text, under [KEY_IMAGE].
 *    Like shared text, it only opens the screen; reading its text needs the
 *    user's tap, and the picture itself is never sent anywhere.
 *  - **[ScreenshotOcr]** owns the `phishguard/screenshot` channel: the photo
 *    picker and the on-device reading.
 *  - **FR-16:** `phishguard/share_out` opens the system share sheet for a
 *    warning text Dart built from fixed sentences. The user picks the app and
 *    the person; nothing is chosen for them, and nothing is sent by the app.
 */
class MainActivity : FlutterActivity() {

    private var channel: MethodChannel? = null
    private var officialSiteChannel: MethodChannel? = null
    private var shareOutChannel: MethodChannel? = null
    private var dialerChannel: MethodChannel? = null
    private var screenshotOcr: ScreenshotOcr? = null

    /** One background thread for reading pictures and recognising text. */
    private val worker: ExecutorService = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    /** The most recent captured share, until Dart takes it. */
    private var pending: Map<String, Any?>? = null

    private var nextId = 1L

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .apply { setMethodCallHandler(::onMethodCall) }
        officialSiteChannel =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, OFFICIAL_SITE_CHANNEL)
                .apply { setMethodCallHandler(::onOfficialSiteCall) }
        shareOutChannel =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SHARE_OUT_CHANNEL)
                .apply { setMethodCallHandler(::onShareOutCall) }
        dialerChannel =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DIALER_CHANNEL)
                .apply { setMethodCallHandler(::onDialerCall) }
        screenshotOcr = ScreenshotOcr(this, flutterEngine.dartExecutor.binaryMessenger, worker)
        capture(intent)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        officialSiteChannel?.setMethodCallHandler(null)
        officialSiteChannel = null
        shareOutChannel?.setMethodCallHandler(null)
        shareOutChannel = null
        dialerChannel?.setMethodCallHandler(null)
        dialerChannel = null
        screenshotOcr?.dispose()
        screenshotOcr = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onDestroy() {
        super.onDestroy()
        worker.shutdown()
    }

    @Deprecated("FlutterActivity still delivers picker results here.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (screenshotOcr?.onActivityResult(requestCode, resultCode, data) == true) {
            return
        }
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // Keep getIntent() current, so a later recreation sees the intent that
        // is actually on screen rather than the one the app launched with.
        setIntent(intent)
        if (capture(intent)) {
            push()
        }
    }

    private fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            METHOD_TAKE_PENDING -> {
                val payload = pending
                pending = null
                result.success(payload)
            }
            else -> result.notImplemented()
        }
    }

    /**
     * FR-30-16: opens the official destination named by the `id` argument.
     *
     * Returns false, opening nothing, for an id not in [OFFICIAL_SITES], in a
     * build that is not debuggable (G-009-R not recorded), or when no browser
     * can take the address.
     */
    private fun onOfficialSiteCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != METHOD_OPEN_OFFICIAL_SITE) {
            result.notImplemented()
            return
        }
        val debuggable = (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        val url = OFFICIAL_SITES[call.argument<String>(KEY_DESTINATION_ID)]
        if (!debuggable || url == null) {
            result.success(false)
            return
        }
        val view = Intent(Intent.ACTION_VIEW, Uri.parse(url))
            .addCategory(Intent.CATEGORY_BROWSABLE)
        try {
            startActivity(view)
            result.success(true)
        } catch (e: ActivityNotFoundException) {
            result.success(false)
        }
    }

    /**
     * FR-32 (Feature 014): opens the dialler with the `number` argument filled
     * in. ACTION_DIAL needs no permission and never places a call; the user
     * presses call. Anything that is not a plain phone number is refused, so
     * no other kind of URI can be opened from here. Returns false when the
     * number is refused or no dialler can take it.
     */
    private fun onDialerCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != METHOD_DIAL) {
            result.notImplemented()
            return
        }
        val number = call.argument<String>(KEY_NUMBER)
        if (number == null || !DIAL_NUMBER.matches(number)) {
            result.success(false)
            return
        }
        val dial = Intent(Intent.ACTION_DIAL, Uri.parse("tel:$number"))
        try {
            startActivity(dial)
            result.success(true)
        } catch (e: ActivityNotFoundException) {
            result.success(false)
        }
    }

    /**
     * FR-16: opens the system share sheet for a warning text.
     *
     * Dart builds the text from fixed sentences (no message, link, name or
     * number). The chooser lets the user pick the app and the person; nothing
     * is preselected. Returns false when nothing could open it.
     */
    private fun onShareOutCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != METHOD_SHARE_TEXT) {
            result.notImplemented()
            return
        }
        val text = call.argument<String>(KEY_TEXT)
        val title = call.argument<String>(KEY_TITLE)
        if (text.isNullOrBlank() || text.length > MAX_SHARE_OUT_LENGTH) {
            result.success(false)
            return
        }
        val send = Intent(Intent.ACTION_SEND)
            .setType("text/plain")
            .putExtra(Intent.EXTRA_TEXT, text)
        // PhishGuard accepts shared text itself; offering it here would only
        // loop the warning back into the input.
        val chooser = Intent.createChooser(send, title).putExtra(
            Intent.EXTRA_EXCLUDE_COMPONENTS,
            arrayOf(ComponentName(this, MainActivity::class.java)),
        )
        try {
            startActivity(chooser)
            result.success(true)
        } catch (e: ActivityNotFoundException) {
            result.success(false)
        }
    }

    /**
     * Parks the shared text carried by [intent], if any.
     *
     * Returns true only when a new payload was parked. An intent is stamped
     * [EXTRA_CONSUMED] once read: `getIntent()` keeps returning the launch
     * intent, so without the stamp any activity recreation that re-ran
     * [configureFlutterEngine] would re-deliver the same share.
     *
     * Blank text is dropped here rather than in Dart as well, so a whitespace
     * share never even becomes a payload (FR-23.7).
     */
    private fun capture(intent: Intent?): Boolean {
        if (intent == null || intent.getBooleanExtra(EXTRA_CONSUMED, false)) {
            return false
        }
        if (intent.action == Intent.ACTION_SEND && intent.type?.startsWith("image/") == true) {
            captureImage(intent)
            return false // parked and pushed once the picture has been read
        }
        val source = when (intent.action) {
            Intent.ACTION_SEND -> SOURCE_SHARE
            Intent.ACTION_PROCESS_TEXT -> SOURCE_PROCESS_TEXT
            else -> return false
        }
        val key = if (source == SOURCE_SHARE) {
            Intent.EXTRA_TEXT
        } else {
            Intent.EXTRA_PROCESS_TEXT
        }
        // getCharSequenceExtra, not getStringExtra: a shared extra may be a
        // styled CharSequence, which getStringExtra returns as null.
        val text = intent.getCharSequenceExtra(key)?.toString() ?: return false
        if (text.isBlank()) {
            return false
        }
        intent.putExtra(EXTRA_CONSUMED, true)
        pending = mapOf(
            KEY_ID to nextId++,
            KEY_TEXT to text,
            KEY_SOURCE to source,
        )
        return true
    }

    /**
     * Feature 011: reads a shared screenshot into memory, off the UI thread,
     * then parks and pushes it like shared text. A picture that fails the
     * checks is still handed over, as a refusal with its reason, so the user
     * learns why nothing happened. A caption shared with it is ignored.
     */
    private fun captureImage(intent: Intent) {
        val uri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }
        intent.putExtra(EXTRA_CONSUMED, true)
        val id = nextId++
        val resolver = contentResolver
        worker.execute {
            val outcome = if (uri == null) {
                ImageIntake.Refused(ImageIntake.REASON_UNREADABLE)
            } else {
                ImageIntake.read(resolver, uri)
            }
            main.post {
                pending = mapOf(
                    KEY_ID to id,
                    KEY_SOURCE to SOURCE_SHARE,
                    KEY_IMAGE to outcome.toMap(),
                )
                push()
            }
        }
    }

    /** Pushes the parked payload to Dart, clearing it once Dart acknowledges. */
    private fun push() {
        val payload = pending ?: return
        val id = payload[KEY_ID]
        channel?.invokeMethod(
            METHOD_ON_SHARED,
            payload,
            object : MethodChannel.Result {
                override fun success(result: Any?) {
                    // Only clear if a newer share has not replaced it meanwhile.
                    if (pending?.get(KEY_ID) == id) {
                        pending = null
                    }
                }

                // Leave the payload parked on failure: Dart's next pull gets it.
                override fun error(code: String, message: String?, details: Any?) = Unit

                override fun notImplemented() = Unit
            },
        )
    }

    private companion object {
        const val CHANNEL = "phishguard/shared_text"
        const val METHOD_TAKE_PENDING = "takePendingSharedText"
        const val METHOD_ON_SHARED = "onSharedText"

        const val KEY_ID = "id"
        const val KEY_TEXT = "text"
        const val KEY_SOURCE = "source"
        const val KEY_IMAGE = "image"

        const val SOURCE_SHARE = "share"
        const val SOURCE_PROCESS_TEXT = "processText"

        /** Private marker: this intent's shared text has already been read. */
        const val EXTRA_CONSUMED = "com.example.phishguard.SHARE_CONSUMED"

        const val OFFICIAL_SITE_CHANNEL = "phishguard/official_site"
        const val METHOD_OPEN_OFFICIAL_SITE = "open"
        const val KEY_DESTINATION_ID = "id"

        const val SHARE_OUT_CHANNEL = "phishguard/share_out"

        const val DIALER_CHANNEL = "phishguard/dialer"
        const val METHOD_DIAL = "dial"
        const val KEY_NUMBER = "number"

        /** A plain phone number: an optional `+`, then 2 to 15 digits. */
        val DIAL_NUMBER = Regex("^\\+?[0-9]{2,15}$")
        const val METHOD_SHARE_TEXT = "shareText"
        const val KEY_TITLE = "title"

        /** The warning is a few sentences; anything longer is not one. */
        const val MAX_SHARE_OUT_LENGTH = 4000

        /**
         * FR-30-15: the official destinations, by id. Must equal the Dart
         * registry (`lib/domain/references/registry.dart`); a unit test
         * compares them. Research R4 records how each was identified.
         */
        val OFFICIAL_SITES: Map<String, String> = mapOf(
            "israel-post-home" to "https://www.israelpost.co.il/",
            "israel-police-fine-payment" to "https://www.gov.il/he/service/police_fine_payment",
        )
    }
}
