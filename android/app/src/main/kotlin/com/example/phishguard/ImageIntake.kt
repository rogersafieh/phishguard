package com.example.phishguard

import android.content.ContentResolver
import android.graphics.BitmapFactory
import android.net.Uri
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.InputStream

/**
 * FR-03 (PRD Amendment 008): reads one picture the user chose, into memory.
 *
 * A picture is accepted only if it is PNG or JPEG, recognised by its signature
 * bytes (never by a name or a declared type), at most [MAX_BYTES], and of a
 * sane size. Nothing here writes a file, fills a cache or logs: the bytes go
 * back to Dart for the preview and are dropped with the screen.
 *
 * Only Android's own decoder looks inside the bytes here, and only for the
 * width and height ([BitmapFactory.Options.inJustDecodeBounds]).
 */
object ImageIntake {
    /** FR-03: at most 10 MB. */
    const val MAX_BYTES = 10 * 1024 * 1024

    /** Larger pictures are refused rather than decoded (memory). */
    const val MAX_PIXELS = 50_000_000L

    /** Anything smaller holds no readable text, or is not really a picture. */
    const val MIN_SIDE = 16

    const val REASON_TOO_LARGE = "too_large"
    const val REASON_UNSUPPORTED = "unsupported"
    const val REASON_DAMAGED = "damaged"
    const val REASON_UNREADABLE = "unreadable"

    /** The result of reading or checking one picture. */
    sealed interface Outcome {
        /** The platform-channel form of this outcome. */
        fun toMap(): Map<String, Any?>
    }

    /** A picture that passed every check. */
    class Accepted(val bytes: ByteArray, val width: Int, val height: Int) : Outcome {
        override fun toMap(): Map<String, Any?> = mapOf(
            "status" to "picked",
            "bytes" to bytes,
            "width" to width,
            "height" to height,
        )
    }

    /** A picture that was refused, and why. */
    class Refused(val reason: String) : Outcome {
        override fun toMap(): Map<String, Any?> = mapOf("status" to "refused", "reason" to reason)
    }

    /**
     * Reads [uri] with [resolver]. Only `content://` addresses are read: a
     * `file://` address in a share could point at this app's own private
     * files, so it is refused outright.
     */
    fun read(resolver: ContentResolver, uri: Uri): Outcome {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) {
            return Refused(REASON_UNREADABLE)
        }
        val bytes = try {
            resolver.openInputStream(uri)?.use(::readCapped) ?: return Refused(REASON_UNREADABLE)
        } catch (e: SecurityException) {
            return Refused(REASON_UNREADABLE)
        } catch (e: IOException) {
            return Refused(REASON_UNREADABLE)
        } catch (e: IllegalArgumentException) {
            return Refused(REASON_UNREADABLE)
        }
        return if (bytes == null) Refused(REASON_TOO_LARGE) else check(bytes)
    }

    /** Checks bytes already in memory (also those that come back from Dart). */
    fun check(bytes: ByteArray): Outcome {
        if (bytes.size > MAX_BYTES) {
            return Refused(REASON_TOO_LARGE)
        }
        if (!isPng(bytes) && !isJpeg(bytes)) {
            return Refused(REASON_UNSUPPORTED)
        }
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        val width = bounds.outWidth
        val height = bounds.outHeight
        if (width < MIN_SIDE || height < MIN_SIDE) {
            return Refused(REASON_DAMAGED)
        }
        if (width.toLong() * height.toLong() > MAX_PIXELS) {
            return Refused(REASON_TOO_LARGE)
        }
        return Accepted(bytes, width, height)
    }

    /** Reads at most [MAX_BYTES]; returns null if there is more. */
    private fun readCapped(input: InputStream): ByteArray? {
        val out = ByteArrayOutputStream()
        val buffer = ByteArray(64 * 1024)
        var total = 0
        while (true) {
            val count = input.read(buffer)
            if (count < 0) {
                break
            }
            total += count
            if (total > MAX_BYTES) {
                return null
            }
            out.write(buffer, 0, count)
        }
        return out.toByteArray()
    }

    private val PNG_SIGNATURE = byteArrayOf(
        0x89.toByte(), 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
    )

    private fun isPng(bytes: ByteArray): Boolean =
        bytes.size >= PNG_SIGNATURE.size &&
            PNG_SIGNATURE.indices.all { bytes[it] == PNG_SIGNATURE[it] }

    private fun isJpeg(bytes: ByteArray): Boolean =
        bytes.size >= 3 &&
            bytes[0] == 0xFF.toByte() && bytes[1] == 0xD8.toByte() && bytes[2] == 0xFF.toByte()
}
