# Feature 010 quickstart: run, test and hand over

All commands run from the repository root on Windows (Git Bash or PowerShell).
`adb` is `%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe`. Nothing here deploys,
publishes or calls a paid service, except step R, which only the owner runs.

## A. The real Worker with the local AI stand-in (no key, nothing billable)

```sh
node server/staging/ai-stub/anthropic_stub.mjs 8790
cd server && npx wrangler dev -c staging/ai-stub/wrangler.toml --env-file staging/ai-stub/empty.env --local
```

Expected: the Worker prints `Ready on http://127.0.0.1:8787`. Test paths and what
keeps it local: `server/staging/ai-stub/README.md`.

## B. The production entry with no key

```sh
cd server && npx wrangler dev --ip 127.0.0.1 --port 8788 --local
```

The link check answers for real. The AI check answers 503 NOT_CONFIGURED, and the
app says the service is not configured and the message was not sent to the model.

## C. Device tests against a live Worker (emulator)

```sh
adb -s emulator-5556 reverse tcp:8787 tcp:8787
flutter test integration_test/ai_check_live_worker_test.dart -d emulator-5556 --dart-define=API_BASE_URL=http://127.0.0.1:8787

adb -s emulator-5556 reverse tcp:8788 tcp:8788
flutter test integration_test/link_check_live_worker_test.dart integration_test/evidence_summary_live_worker_test.dart -d emulator-5556 --dart-define=API_BASE_URL=http://127.0.0.1:8788
```

Expected: 7/7 and 5/5.

## D. A physical Android phone (owner)

1. On the phone: Settings → About → tap "Build number" 7 times; then Developer
   options → USB debugging on. Connect by USB and accept the computer's key.
2. Start A (both terminals).
3. ```powershell
   powershell -ExecutionPolicy Bypass -File tool\device_test\phone_test.ps1
   ```
   It checks the Worker, runs `adb reverse tcp:8787 tcp:8787`, installs
   `%LOCALAPPDATA%\phishguard-builds\010-beta-readiness\phishguard-device-test-profile.apk`
   and opens the app. Check the APK first against `SHA256SUMS.txt` in the same folder.
4. Try: paste a message; share one from SMS or WhatsApp (Share → PhishGuard AI);
   both languages; a link check from the summary; system font at 200 %; TalkBack.
   Every AI answer is the stand-in's ("תשובת דמה מקומית").
5. Afterwards: `phone_test.ps1 -Remove`, or unplug the cable.

Nothing is reachable from the Wi-Fi or the internet at any point: the Worker binds
127.0.0.1 and the phone reaches it only through the adb cable.

To rebuild the APK:
`flutter build apk --profile --dart-define=API_BASE_URL=http://127.0.0.1:8787`.

## E. Release checks

```sh
flutter build apk --release --dart-define=API_BASE_URL=http://127.0.0.1:8787 --dart-define=COMMUNITY_REPORTS_DEV=true --dart-define=OFFICIAL_REFERENCES_DEV=true
```

- The content scan of `libapp.so` (FR-28/FR-30 strings, stand-in strings,
  `sk-ant-`) must find 0, with the Hebrew controls present.
- `aapt dump badging` lists INTERNET, ACCESS_NETWORK_STATE and the app-private
  receiver permission only, and no `application-debuggable`.
- Installed and given that `http://` address, the app must show "not configured"
  and send nothing: release accepts `https://` only.

## R. The first real AI request (owner only; billable, a fraction of a cent)

Only after the owner decides to (checklist §2). With a key in a local
`server/.dev.vars` (never committed) and the production entry from B:

```sh
cd server && npx wrangler dev --ip 127.0.0.1 --port 8788 --local
adb -s emulator-5556 reverse tcp:8788 tcp:8788
flutter run -d emulator-5556 --dart-define=API_BASE_URL=http://127.0.0.1:8788
```

Check one message in each language. Expected: a level, reasons with no stand-in
label, and a server log line with status 200. Then try a harmless message to see
"low". If the answer is 502 SCHEMA_INVALID or UPSTREAM_ERROR, stop and keep the
`requestId`: the request shape needs adjusting, not the key.

## Regression

```sh
flutter analyze
flutter test
cd server && npm test && npm run test:workers && npm run typecheck
```
