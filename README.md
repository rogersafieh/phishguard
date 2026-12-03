# PhishGuard

Independent coursework project by Rojeh Safieh (רוג'יה סאפיה). The product documents describe a Hebrew-first Android app for checking a suspicious message before the user acts on it. The Flutter code in this repository does not do that yet.

**Status of the code:** the app is the default Flutter counter sample, renamed `phishguard`. It shows a count and an add button. It does not read messages, parse links, call a model, or produce a risk result. `lib/main.dart` also does not compile as checked in (see [How to run](#how-to-run)).

TODO for Rojeh: add a one-line public bio (degree, year, track) if it should appear here. The repository records the name and the course below, not a degree title.

## Threat the documents address

The threat is described in the Hebrew product documents, not in the application code.

- [`docs/הצעה לפרויקט - PhishGuard AI.pdf`](docs/הצעה%20לפרויקט%20-%20PhishGuard%20AI.pdf) (2 pages) is the project proposal.
- [`docs/PhishGuard_AI_PRD.pdf`](docs/PhishGuard_AI_PRD.pdf) (21 pages, version 1.0, 18 November 2026) is the product requirements document. PDF metadata names the author רוג'יה סאפיה. The course recorded there is "פיתוח אפליקציות מובייל חכמות עם AI" (smart mobile apps with AI), lecturer חאלד זועבי.
- [`.specify/memory/constitution.md`](.specify/memory/constitution.md) (version 2.0.0, ratified 19 November 2026) is an engineering constitution that points at the PRD. It is a rule set for future work. It is not a description of code that exists.

As specified in the PRD, PhishGuard AI would let a person paste text or choose a screenshot of a message (SMS, a messaging app, or email), confirm what leaves the device, and receive a categorical risk level with a short explanation and a suggested next step. The stated audience is Hebrew-speaking smartphone users who have trouble judging a suspicious message, with extra attention to older adults, people without a technical background, and small-business owners. The PRD says that audience is a planning assumption: no user interviews were done for the document.

The same PRD says the product must not read SMS, WhatsApp, email, contacts, or location in the background, must not block messages or sites, must not scan for malware, and must not promise that unmarked content is safe. Risk, in the PRD, is one of four labels (`low`, `medium`, `high`, `unknown`), not a probability.

The two-page proposal includes an example result written as a percentage and a red/yellow/green scale. The later PRD says that example must not be shown to users, because no calibration exists. Neither document reports a measured detection rate, a user study, or a test of an implemented app. Do not treat numbers in those PDFs as results.

## Features that exist in the code

`lib/main.dart` is the only Dart application file.

- `main` starts a `MaterialApp` titled `Flutter Demo`.
- The home page is `MyHomePage`, titled `Flutter Demo Home Page`.
- A `FloatingActionButton` calls `_incrementCounter`, which adds 1 to an in-memory `int` and rebuilds the screen.
- The theme seed is `Colors.deepPurple`.
- There is no navigation, networking, storage, permissions flow, or localization.

`test/widget_test.dart` is the matching counter smoke test: it expects the text `0`, taps `Icons.add`, and expects `1`.

Platform folders (`android`, `ios`, `web`, `windows`, `linux`, `macos`) are the Flutter project template with the app name set to `phishguard`. Android's `MainActivity` is an empty `FlutterActivity`. No platform channel or custom native logic is added.

Also in the tree, and not application features:

- Spec Kit templates under `.specify/` and skill files under `.claude/skills/`. No feature `spec.md`, `plan.md`, or `tasks.md` has been generated.
- `.gitignore` rules that keep `.env`, `*.pem`, `*.key`, `secrets/`, keystores, and `android/local.properties` out of git. No `.env` or `.env.example` is checked in.

Nothing in `lib/` or `test/` implements pasting a message, screenshot OCR, URL inspection, a risk report, history, settings, sharing, a chat, or a server.

## Tech stack

Declared and present:

| Piece | What the repo pins |
| --- | --- |
| App | Flutter, package name `phishguard`, version `1.0.0+1`, `publish_to: none` |
| Language | Dart. `pubspec.yaml` requires SDK `^3.13.7` |
| Flutter revision | Stable channel, revision `c197ca5199e9ee5661e865596c9c07294dfab51c` in `.metadata` |
| Runtime dependency | `cupertino_icons` `^1.0.8` (declared; `lib/main.dart` does not import it) |
| Dev dependency | `flutter_test` (SDK), `flutter_lints` `^6.0.0` |
| UI | Material, `uses-material-design: true`. No image assets and no custom fonts |
| Analyzer | `analysis_options.yaml` includes `package:flutter_lints/flutter.yaml` and excludes `build/` plus the platform directories |
| Android | Kotlin `MainActivity`. Android Gradle Plugin `9.1.0`, Kotlin `2.4.0`, Gradle `9.3.1`, Java 17. `applicationId` and namespace `com.example.phishguard`. `minSdk`, `targetSdk`, and `compileSdk` are left to the Flutter Gradle plugin (not pinned in this repo) |
| iOS | Bundle id `com.example.phishguard`, display name `Phishguard` |
| macOS | Product name `phishguard`, bundle id `com.example.phishguard` |
| Linux | Binary and window title `phishguard`, application id `com.example.phishguard` |
| Windows | Binary and window title `phishguard` |
| Web | `web/index.html` and `web/manifest.json` title `phishguard`, description "A new Flutter project." |

`pubspec.yaml` description is still "A new Flutter project."

Not present as dependencies or source: an HTTP client, an OCR or LLM SDK, a database, secure storage, or a backend service.

## Architecture

### What is in the repository

One Dart library. The platform runners only embed it.

```mermaid
flowchart TD
  main["main()"] --> MyApp
  MyApp["MyApp StatelessWidget"] --> MaterialApp
  MaterialApp --> Home["MyHomePage title: Flutter Demo Home Page"]
  Home --> State["_MyHomePageState"]
  State --> Label["Text: counter value"]
  State --> Button["FloatingActionButton Icons.add"]
  Button -->|"_incrementCounter"| State
```

Android, iOS, web, Windows, Linux, and macOS each have the generated Flutter runner. The Android release build type is configured to sign with the debug keystore (`android/app/build.gradle.kts`). `INTERNET` is declared only on the debug and profile manifests, with the template comment that the Flutter tool uses it for hot reload. The main Android manifest does not request it.

### What the PRD describes, and this tree does not contain

The PRD and constitution describe a future shape: a Flutter client talks only to a project-owned HTTPS proxy; the proxy holds provider keys and calls OCR and an LLM; the phone keeps an encrypted local report history and does not store the original image or the full source message. Planned routes named in the PRD are `POST /v1/ocr` and `POST /v1/analyze` (`POST /v1/chat` is marked post-MVP).

There is no server, no API client, no schema validator, no database, and no `test/corpus/` directory in this repository. The constitution's required layers (presentation, state, domain, data, platform services) are not created. The constitution says the MVP target is Android only and that iOS and web are out of scope; the Flutter template for those platforms, plus desktop, is still in the tree.

```mermaid
flowchart LR
  subgraph docs ["Described in the PRD only"]
    User["User pastes text or picks a screenshot"] --> App["Flutter client"]
    App --> Proxy["Project HTTPS proxy"]
    Proxy --> Providers["OCR and LLM providers, not chosen"]
    App --> Local["Encrypted on-device reports"]
  end
```

## How to run

Install the Flutter SDK on the stable channel at the revision in `.metadata` (Dart SDK `^3.13.7`). Android builds also need a local `android/local.properties` with `flutter.sdk` set. That file is gitignored and is not in the repo.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

`flutter run -d <device>` selects a target. The checked-in entrypoint is not valid Dart, so analyze, test, and run fail until these two lines are fixed:

- `lib/main.dart` line 31: `colorScheme: .fromSeed(...)` is missing the `ColorScheme` receiver. The Flutter template writes `ColorScheme.fromSeed`.
- `lib/main.dart` line 105: `mainAxisAlignment: .center` is missing the `MainAxisAlignment` receiver. The Flutter template writes `MainAxisAlignment.center`.

TODO for Rojeh: restore those two identifiers if the omission was accidental. This README does not change them.

After that, the screen is the counter. `flutter test` runs the single counter widget test.

Android release notes already in the Gradle file: `applicationId` is still `com.example.phishguard`, and release signing uses the debug keys.

## How detection works

It does not. There is no detector in this repository.

The only behavior implemented is `_incrementCounter` in `lib/main.dart`: it increments an integer in widget state. No URL is parsed, no text is classified, no image is read, and no request is sent.

The PRD describes a future check, which is not built: the user starts it, confirms the exact text or image, a proxy returns JSON with `riskLevel` in `{low, medium, high, unknown}` plus findings, a summary, actions, limitations, and version fields, and a response that fails that shape is a failure rather than a report. The PRD also says a local URL-structure helper would label structural traits without fetching the link, querying a reputation service, or opening it. Provider choice is an open question in the PRD (Q-01). No provider, prompt, schema code, or helper is in the source tree.

## Limitations visible from this repository

- The application code is the Flutter starter counter, and `lib/main.dart` does not compile.
- No phishing, social-engineering, OCR, or link analysis is implemented. No accuracy figure is measured here.
- The widget test covers the counter only.
- Package id `com.example.phishguard` and debug release signing are still the template defaults (`android/app/build.gradle.kts` marks both as TODOs).
- SDK levels for Android are not pinned in-repo; they follow the Flutter plugin.
- The PRD's MVP screens, requirements FR-01–FR-17, local storage, proxy, and tests are not in the source tree. A relative schedule and open questions (including provider choice and whether iOS is required) are written in PRD section 15. They are planning text.
- `.gitignore` allows an `.env.example`, but that file is not in the repo.

TODO for Rojeh: confirm the English spelling and bio line, and whether the public README should keep pointing at the Hebrew PDFs as the source of product intent.
