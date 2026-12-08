# Feature 010 quickstart: run, test and hand over

All commands run from the repository root on Windows (Git Bash or PowerShell).
`adb` is `%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe`. Nothing here deploys,
publishes or calls a paid service, except step R, which only the owner runs after
an explicit decision. Step K prepares a key without spending anything.

## A. The real Worker with the local AI stand-in (no key, nothing billable)

```sh
node server/staging/ai-stub/anthropic_stub.mjs 8790
cd server && npx wrangler dev -c staging/ai-stub/wrangler.toml --env-file staging/ai-stub/empty.env --local
```

Expected: the Worker prints `Ready on http://127.0.0.1:8787`. The stand-in answers
in the language the Worker asks for, which is the app's language (Feature 010): a
Hebrew label "תשובת דמה מקומית", or "Local stand-in answer" in English. Test paths
and what keeps it local: `server/staging/ai-stub/README.md`.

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

Expected: 9/9 (including an English interface with a Hebrew message answered in
English, and the reverse) and 5/5.

## D. A physical Android phone (owner)

1. On the phone: Settings → About → tap "Build number" 7 times; then Developer
   options → USB debugging on. Connect by USB and accept the computer's key.
2. Start A (both terminals).
3. ```powershell
   powershell -ExecutionPolicy Bypass -File tool\device_test\phone_test.ps1
   ```
   It checks the Worker, runs `adb reverse tcp:8787 tcp:8787`, installs
   `%LOCALAPPDATA%\phishguard-builds\011-screenshot-ocr-share-warning\phishguard-device-test-profile.apk`
   (the newest build; the Feature 010 build stays in its own folder) and opens the
   app. Check the APK first against `SHA256SUMS.txt` in the same folder.
4. Try: paste a message; share one from SMS or WhatsApp (Share → PhishGuard AI);
   both languages; a link check from the summary; system font at 200 %; TalkBack;
   a screenshot (Home → "Check a screenshot", or Share → PhishGuard AI from the
   gallery or WhatsApp) and "Share a warning" on its report.
   Every AI answer is the stand-in's ("תשובת דמה מקומית", or "Local stand-in
   answer" when the app is in English), in the app's language whatever the
   message's language.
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

## K. An Anthropic API key for local testing (owner; nothing is billed yet)

The aim: the Worker on your own computer can call Anthropic, while the key never
appears in the source code, in Git, in a log, in a screenshot or in the app.

1. **Create the key.** Sign in at <https://console.anthropic.com>. Create a separate
   workspace for this (for example `phishguard-local`) and give it a low **spend
   limit** in the workspace's limits (for example $5 a month). That is a second
   ceiling, enforced by Anthropic, independent of the Worker. In that workspace,
   open **API keys → Create key**, name it (for example `phishguard-local-dev`) and
   copy it. The Console shows it only once. It starts with `sk-ant-`.

   (`ant auth login` signs the Anthropic command-line tool in without a key, but the
   Worker reads only `ANTHROPIC_API_KEY`, so it does not help here. If you use it
   for other work and Claude Code warns that its own `/login` is expiring, run
   `/login` first. Otherwise Claude Code can switch to that sign-in without asking,
   and the conversation would be billed to the Console organisation.)

2. **Put it in `server\.dev.vars`, and only there.** That file is on your computer
   only and Git ignores it. In PowerShell, from the repository root:

   ```powershell
   notepad server\.dev.vars
   ```

   Find the line `ANTHROPIC_API_KEY=` and paste the key straight after the `=`, with
   no quotes and no spaces. While you are there, set the approved test budget:
   `DAILY_CEILING_CENTS=50` ($0.50 a day), `SPEND_ALERT_PERCENTS=50,80,100` and
   `ALERT_WEBHOOK_URL=` left empty (no external webhook). Save and close.
   (`npm run dev:real-test`, used in step 5 and in R, forces these three values
   whatever the file says, so a typo here cannot raise the budget.)

   Never put the key in `server\.dev.vars.example`, `wrangler.toml` or any other
   file Git tracks. Never type it after `--var` on a command line (it stays in your
   shell history). Never paste it into a chat, an issue or a screenshot.

3. **Check that Git ignores it.**

   ```powershell
   git check-ignore -v server/.dev.vars
   git status --short
   ```

   The first command prints `server/.gitignore:7:.dev.vars  server/.dev.vars`. The
   second must **not** list `server/.dev.vars`.

4. **Check that it is in place without showing it.**

   ```powershell
   Select-String -Path server\.dev.vars -Pattern '^ANTHROPIC_API_KEY=sk-ant-' -Quiet
   ```

   This prints `True` and nothing else.

5. **Start the Worker on this computer only**, with the approved budget:
   `cd server; npm run dev:real-test`. That is `wrangler dev --ip 127.0.0.1 --port
   8788 --local` with `DAILY_CEILING_CENTS:50`, `SPEND_ALERT_PERCENTS:50,80,100` and
   an empty `ALERT_WEBHOOK_URL` forced on the command line (a unit test,
   `server/test/real_test_budget.test.ts`, keeps the script that way). Wrangler's
   start-up list names the key and the three budget variables, each with its value
   shown as `(hidden)`. The Worker never logs it: its log lines
   hold the request id, the duration and the status only. Do not use `--ip 0.0.0.0`,
   `--remote` or a tunnel (cloudflared, ngrok): each would take the Worker off this
   computer.

6. **Why the key cannot reach the APK.** The app is built with one value,
   `API_BASE_URL`, and talks to the Worker; the key stays in the Worker. Never pass
   the key as a `--dart-define`. The release check (E) searches the APK for `sk-ant-`
   and must find nothing.

7. **Afterwards.** Empty the line again (`ANTHROPIC_API_KEY=`), and delete or disable
   the key in the Console when local testing is over. If the key is ever exposed (in
   a commit, a paste or a screenshot), delete it in the Console at once and create a
   new one.

## R. One real AI request (owner only, after an explicit decision; billable)

**Prerequisites:** the owner's explicit authorisation, K done (key, Console spend
limit, `DAILY_CEILING_CENTS=50`), and nothing else using that key.

**What is sent:** one fixed, synthetic Hebrew parcel-scam message (no personal data;
its link uses the reserved `.example` domain), with the answer language Hebrew.

**Models:** `claude-haiku-5-5` answers. **If Haiku refuses** (its answer stops with
`stop_reason: "refusal"`), **the Worker makes a second, separately billed request** to
`claude-sonnet-5-5`. That is unlikely for this message. Both requests fall inside the
6 cents the Worker reserves before the first call, and both count against the
50-cent daily ceiling. No other error triggers the second request, and the Worker
never retries the same model.

**Expected cost** (Haiku 5.5: $0.10 per million input tokens and $0.50 per million
output tokens; Sonnet 5.5: $2 and $10):

| Case | Cost |
|---|---|
| Expected: about 1,500 to 2,000 input tokens (prompt, report schema, message) and 400 to 800 output tokens, Haiku only | about 0.035 to 0.06 cent |
| Most for this message, Haiku only (output capped at 2,048 tokens) | 0.14 cent |
| Most for this message if Haiku refuses and Sonnet answers | about 2.8 cents |
| Reserved by the Worker before the call (any message, both models at their caps) | 6 cents |

**Steps:**

1. Terminal 1: `cd server; npm run dev:real-test` (the 50-cent ceiling and the
   50/80/100 % alerts, no webhook).
2. Terminal 2, from the repository root, a dry run that sends nothing:
   `node server/scripts/one_real_request.mjs --language he`.
   It prints the target, the message, the models and the costs above.
3. When authorised, the one request:
   `node server/scripts/one_real_request.mjs --language he --authorise-one-billable-request`.
   It sends exactly one request to `127.0.0.1` only and never retries.
4. Expected: `HTTP 200`, `Model: claude-haiku-5-5`, `Policy: 1.1.0`, a level
   (probably `high`), Hebrew reasons with **no** stand-in label, and the line "This was
   a real answer". The Worker's log shows one `POST /v1/analyze 200`.
5. Check the cost in the Console under **Usage** (it can take a few minutes to
   appear).
6. An English request (`--language en`), and checks from the app
   (`flutter run -d emulator-5556 --dart-define=API_BASE_URL=http://127.0.0.1:8788`
   after `adb reverse tcp:8788 tcp:8788`), are further billable requests. Each needs
   its own decision.

If the answer is an error, the script says what it means. 503 NOT_CONFIGURED and 429
RATE_LIMITED: nothing reached Anthropic. 502 SCHEMA_INVALID or UPSTREAM_ERROR: stop,
keep the `requestId`, and adjust the request, not the key.

**Safeguards in force:** dry run by default, an explicit flag, one request,
loopback only · Worker bound to 127.0.0.1 · install limit 10 per 10 minutes and IP
limit 60 an hour · 6 cents reserved per request before the call · daily ceiling
(`DAILY_CEILING_CENTS`, a hard stop) · kill switch `DISABLED=true` (503 before any
quota or provider call) · output capped at 2,048 tokens, message at 5,000 characters,
timeouts 20 s and 25 s · optional spend alerts (S) · the Console's workspace spend
limit, enforced by Anthropic · the key only in `server\.dev.vars`, hidden by wrangler,
never logged, never in the app.

## S. Spend alerts, tried locally with no key

Off unless `SPEND_ALERT_PERCENTS` is set (whole percentages of the daily ceiling,
at most 5, for example `50,80`). Each threshold alerts once per UTC day when settled
spend passes it. With alerts on, the ceiling refusing a check also alerts, once a
day. An alert is one `spendAlert` log line and, if `ALERT_WEBHOOK_URL` is set
(`https://`; `http://` only to 127.0.0.1 or localhost), one JSON POST
(`{"text": ..., "alert": {kind, day, percent, spentCents, ceilingCents}}`). It
carries no message, request id, token or IP address. The webhook address is a secret
and is never logged. Alerts never change a decision.

With the approved test budget (50 cents, alerts at 50, 80 and 100 %, no webhook) the
alerts are log lines in the Worker's window only. The Worker reserves 6 cents before
each check, so 8 checks fit in a day and the 9th is refused; settled spend then stays
just under 50 cents, so the 100 % threshold seldom fires on its own. The
`ceiling_reached` alert, logged when the ceiling refuses a check, is the 100 % signal
to watch for.

To see it work with the stand-in, keep step A's first terminal (the Anthropic
stand-in) running, then start a loopback receiver and the stand-in Worker with
alerts on and a tiny ceiling (Git Bash; the state goes to a temporary folder):

```sh
node -e "require('http').createServer((q,s)=>{let b='';q.on('data',c=>b+=c);q.on('end',()=>{console.log(b);s.end('ok')})}).listen(8799,'127.0.0.1')"

cd server && npx wrangler dev -c staging/ai-stub/wrangler.toml --env-file staging/ai-stub/empty.env --local --persist-to "$TEMP/phishguard-alerts-trial" --var DAILY_CEILING_CENTS:7 --var SPEND_ALERT_PERCENTS:5,10 --var ALERT_WEBHOOK_URL:http://127.0.0.1:8799/hook
```

Send checks whose text contains `STUB_REFUSE_PRIMARY` (the Sonnet fallback answers,
about 0.45 cent each). Expected: alerts at 5 % and 10 % in the receiver's window,
then the 4th check is refused (429) with one `ceiling_reached` alert. Delete the
`phishguard-alerts-trial` folder in `%TEMP%` afterwards. On a deployed Worker, set the webhook with
`npx wrangler secret put ALERT_WEBHOOK_URL`.

## Regression

```sh
flutter analyze
flutter test
cd server && npm test && npm run test:workers && npm run typecheck
```
