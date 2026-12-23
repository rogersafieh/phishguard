# PhishGuard AI

A Flutter (Dart) Android app that lets a person check a suspicious message **before**
acting on it. The user pastes a message, shares one into the app, or picks a
screenshot; the app explains which signs are suspicious, gives a risk level with its
reasons and limits, and recommends a safe way to verify. It never promises that
unflagged content is safe.

Built for the course *פיתוח אפליקציות מובייל חכמות עם AI* (144531, תשפ״ז סמסטר א׳),
lecturer Khalid Zoabi, by **Rojeh Safieh** and **Fares Elias**.

Interface and reports are Hebrew-first (right-to-left), with an in-app English
switch. Analysis covers Hebrew and English text.

---

## What it does

| Area | Requirements | Where |
|---|---|---|
| Paste a message, redact details, consent, risk report | FR-02, FR-04, FR-06, FR-08, FR-09, FR-10 | `lib/features/input`, `lib/features/report` |
| Text shared into the app from another app | FR-23 | `lib/features/sharing` |
| Link check without AI (structure and brand impersonation) | FR-07, FR-24 | `lib/domain/urlcheck`, `server/src/url` |
| Israeli scam intelligence engine (offline, deterministic) | FR-26 | `lib/domain/scam_intel` |
| "What the checks found" evidence summary | FR-27 | `lib/features/evidence` |
| Report a scam, moderation, Hebrew/English switch | FR-28, FR-29 | `lib/features/community` |
| Official reference handoff to a verified site | FR-30 | `lib/features/references` |
| Screenshot OCR on the phone, shareable warning | FR-03, FR-05, FR-16 | `lib/features/screenshot` |
| Scam quiz on invented example messages (offline) | FR-31 | `lib/features/quiz`, `lib/domain/quiz` |
| Help after a scam: steps, official numbers (dialler only), one trusted contact | FR-32 | `lib/features/help`, `lib/domain/help` |
| Guide to common scams in Israel, with examples, signs and steps | FR-33 | `lib/features/guide`, `lib/domain/guide` |

Not in scope: reading SMS, notifications or the clipboard in the background,
mailbox access, blocking messages, malware scanning, accounts or cloud sync.

## How it is put together

- **Client** — Flutter, Riverpod, go_router. Hebrew-first RTL, Material 3.
- **Proxy** — a Cloudflare Worker (`server/`) fronting the AI provider. The app
  holds no provider key and never calls a provider directly; keys live only in
  Worker secrets. Output is validated against a schema, and the message text is
  treated as untrusted data, never as instructions.
- **On the phone** — screenshot OCR runs locally; the picture is never transmitted
  or saved. Reports are stored only on the device, with no account.

## Prerequisites

| | Version |
|---|---|
| Flutter | stable, with Dart SDK 3.13.7 or newer |
| Android | API 29+ emulator or device (design target Android 10+) |
| Node.js | 24.x or newer (for the Worker) |

## Run it

### 1. Install and generate

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
cd server && npm install && cd ..
```

### 2. Start the Worker with the local AI stand-in — no API key, nothing billable

In one terminal:

```sh
node server/staging/ai-stub/anthropic_stub.mjs 8790
```

In a second:

```sh
cd server
npx wrangler dev -c staging/ai-stub/wrangler.toml --env-file staging/ai-stub/empty.env --local
```

The Worker listens on `http://127.0.0.1:8787`. Every AI answer comes from the local
stand-in ("תשובת דמה מקומית", or "Local stand-in answer" in English), so the whole
analysis path can be exercised without a provider account.

### 3. Run the app

On an emulator, let it reach the Worker, then start the app:

```sh
adb reverse tcp:8787 tcp:8787
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8787 \
            --dart-define=COMMUNITY_REPORTS_DEV=true \
            --dart-define=OFFICIAL_REFERENCES_DEV=true
```

`API_BASE_URL` is required: without it the app says the service is not configured
and sends nothing. The two `_DEV` flags expose the community-report and
official-reference screens, which are off in a plain build.

Release builds accept `https://` only, so a release APK given an `http://` address
will refuse to send.

### Without the stand-in

```sh
cd server && npx wrangler dev --ip 127.0.0.1 --port 8788 --local
```

The link check answers for real; the AI check returns `503 NOT_CONFIGURED` and the
app states that the message was not sent to the model. To use a real provider,
place `ANTHROPIC_API_KEY` in `server/.dev.vars` (never committed — see
`server/.dev.vars.example`) and run `npx wrangler dev` normally.

## Tests

```sh
flutter analyze
flutter test                    # unit and widget tests
cd server && npm test           # Worker tests
cd server && npm run test:workers
```

Device journeys live in `integration_test/` and need a running Worker and an
emulator; `specs/0*/quickstart.md` lists the exact commands per feature.

## Layout

```
lib/        Flutter client — core, data, domain, features, l10n
server/     Cloudflare Worker proxy — routes, providers, url engine, intel
test/       unit and widget tests
integration_test/  on-device journeys
specs/      specification, plan and tasks per feature (Spec Kit)
docs/       the product PRD and its amendments
```

Every feature traces to a requirement in `docs/PhishGuard_AI_PRD.pdf`; changes to
the PRD are recorded as amendment files in `docs/`, and project rules live in
`.specify/memory/constitution.md`.

## Privacy and safety

- Nothing leaves the device before an explicit confirmation, each time.
- Screenshots are read on the phone and never transmitted or stored.
- Reports keep a masked summary only — never the original message or the picture.
- Links are never tappable from suspicious content, and the app never visits them.
- Risk levels are assessment categories, not probabilities, and a low level still
  advises independent verification.

## Note

Anthropic's Claude assisted with drafting, review and consistency checks. All
content was reviewed and approved by the team members.
