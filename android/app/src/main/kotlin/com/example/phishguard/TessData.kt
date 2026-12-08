package com.example.phishguard

import android.content.Context
import java.io.File
import java.security.MessageDigest

/**
 * The OCR models (Feature 011): `tessdata_fast` for Hebrew, Arabic and English,
 * bundled in the APK's assets (third_party/tesseract/README.md).
 *
 * Tesseract reads its models from a path, so each one is copied once into the
 * app's private no-backup folder. A copy is used only if its SHA-256 matches
 * the value below. Otherwise it is replaced from the APK, and if that copy does
 * not match either, reading is refused ("not available on this phone").
 * Nothing is ever downloaded.
 *
 * The hashes must equal third_party/tesseract/README.md; a Dart unit test
 * compares them with the files themselves.
 */
object TessData {
    val SHA256: Map<String, String> = mapOf(
        "heb" to "11f9e43ab227f786352a50f75c94c2e9906f1baba86d93276da19da7ce0904db",
        "ara" to "e3206d3dc87fd50c24a0fb9f01838615911d25168f4e64415244b67d2bb3e729",
        "eng" to "7d4322bd2a7749724879683fc3912cb542f19906c83bcc1a52132556427170b2",
    )

    /** Checked in this process already; the worker thread is the only caller. */
    private val verified = mutableSetOf<String>()

    /**
     * Makes the models for [languages] ready, and returns the folder to give
     * Tesseract, or null when any of them cannot be made ready.
     */
    fun ensure(context: Context, languages: List<String>): String? {
        val root = File(context.noBackupFilesDir, "tesseract")
        val dir = File(root, "tessdata")
        for (language in languages) {
            if (language in verified) {
                continue
            }
            val expected = SHA256[language] ?: return null
            val target = File(dir, "$language.traineddata")
            if (!(target.isFile && sha256(target) == expected)) {
                if (!install(context, dir, language, expected, target)) {
                    return null
                }
            }
            verified += language
        }
        return root.absolutePath
    }

    private fun install(
        context: Context,
        dir: File,
        language: String,
        expected: String,
        target: File,
    ): Boolean {
        if (!dir.isDirectory && !dir.mkdirs()) {
            return false
        }
        val part = File(dir, "$language.traineddata.part")
        return try {
            context.assets.open("tessdata/$language.traineddata").use { input ->
                part.outputStream().use { output -> input.copyTo(output) }
            }
            if (sha256(part) != expected) {
                part.delete()
                false
            } else {
                target.delete()
                part.renameTo(target)
            }
        } catch (e: java.io.IOException) {
            part.delete()
            false
        }
    }

    private fun sha256(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) {
                    break
                }
                digest.update(buffer, 0, count)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }
}
