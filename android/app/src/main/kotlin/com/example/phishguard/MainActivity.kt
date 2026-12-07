package com.example.phishguard

import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.net.Uri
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
 *
 * It also opens an organisation's official site for FR-30 (Feature 009) on the
 * channel [OFFICIAL_SITE_CHANNEL]. Dart passes a destination **id**, never an
 * address: [OFFICIAL_SITES] is this side's own list, so an address from a
 * message can never be opened from here, and nothing is appended to the
 * listed one. Until gate G-009-R it works only in a debuggable build, which
 * mirrors the Dart gate (`kReleaseMode`).
 */
class MainActivity : FlutterActivity() {

    private var channel: MethodChannel? = null
    private var officialSiteChannel: MethodChannel? = null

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
        capture(intent)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        officialSiteChannel?.setMethodCallHandler(null)
        officialSiteChannel = null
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

        const val OFFICIAL_SITE_CHANNEL = "phishguard/official_site"
        const val METHOD_OPEN_OFFICIAL_SITE = "open"
        const val KEY_DESTINATION_ID = "id"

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
