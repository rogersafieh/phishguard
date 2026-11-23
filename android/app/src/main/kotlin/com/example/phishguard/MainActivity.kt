package com.example.phishguard

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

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
 */
class MainActivity : FlutterActivity() {

    private var channel: MethodChannel? = null

    /** The most recent captured share, until Dart takes it. */
    private var pending: Map<String, Any?>? = null

    private var nextId = 1L

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .apply { setMethodCallHandler(::onMethodCall) }
        capture(intent)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        super.cleanUpFlutterEngine(flutterEngine)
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

        const val SOURCE_SHARE = "share"
        const val SOURCE_PROCESS_TEXT = "processText"

        /** Private marker: this intent's shared text has already been read. */
        const val EXTRA_CONSUMED = "com.example.phishguard.SHARE_CONSUMED"
    }
}
