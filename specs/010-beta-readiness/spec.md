# Feature 010: Product Integration and Beta Readiness

**Feature branch**: `010-beta-readiness`
**Created**: 2026-12-08
**Status**: Implemented locally (see tasks.md, research.md); beta not authorised
**Input**: the owner's instruction of 2026-12-08: "Proceed immediately with Feature
010: Product Integration and Beta Readiness … turning PhishGuard into a genuinely
usable application rather than continuing to build isolated prototypes." No paid
services, push, merge or production deployment are authorised.

## Scope

Feature 010 adds no functional requirement. It integrates and hardens what the
earlier features built, inside the existing envelope (constitution v2.7.0,
Principle VIII), so that a small closed beta becomes possible once the owner takes
the decisions that only the owner can take. It covers:

1. Verifying Feature 009, including that a valid UPU S10 number is never presented
   as proof that Israel Post issued it or that a parcel exists.
2. An audit of every capability, classified as fully functional, locally
   functional, development-only, externally blocked or not implemented.
3. Integration of the authorised capabilities into one consistent experience, with
   synthetic and unapproved capabilities kept out of release builds.
4. Preparing the real AI integration: reviewing the Anthropic configuration,
   request handling, response validation, privacy controls, rate limits and budget
   protections, and listing exactly what the owner must configure. No billable
   request is made.
5. Running the actual local Cloudflare Worker and testing the app against it.
6. Reviewing the Hebrew and English interfaces, accessibility, loading states,
   error handling and mixed-direction text.
7. Preparing physical-phone testing: a secure local backend connection that
   exposes nothing to the network, and an installable test APK.
8. A release security review: sensitive data, secrets, logging, dependencies,
   permissions and production configuration.
9. The minimum genuinely useful beta scope that needs no pending organisational
   permission.
10. The remaining actions that require the owner.

Out of scope: any new FR; real AI calls; deployment; distribution; any change to a
gate (G-008-R, G-009-R, G-009-V, FR-25 G2b/G3b/G7–G9, FR-26 G-006-2..5).

## User scenarios

### US1: A tester checks a message on their own phone (P1)

A tester installs the test build, shares or pastes a suspicious message, confirms
what is sent, and reads the result and "What the checks found", in Hebrew or in
English.

**Acceptance**
1. The request reaches the Worker and the answer comes back on a real network path
   (not a fake in the app), on the emulator and on a USB-connected phone.
2. Every answer state is honest: a level, "unknown" after refusals, "not completed"
   for a broken answer, a provider error, a rate limit or a missing configuration,
   with no level in any failure.
3. Nothing is reachable from the network: the Worker listens on loopback only and
   the phone reaches it through `adb reverse`.

### US2: The owner knows exactly what to configure (P1)

The owner reads one list of what the AI integration needs (secrets, limits,
ceilings, models, alerting, logging) and of every decision that is theirs.

### US3: A release build contains only what is authorised (P1)

A release build makes the AI and link checks over HTTPS only, requests no
permission beyond INTERNET, keeps app data out of backups, and contains no
synthetic or unapproved capability.

## Requirements

- **BR-01** A valid UPU S10 format is never presented as proof of issuer, of a real
  parcel or of a genuine message (FR-30 wording; presentation only).
- **BR-02** The AI request each model receives is one that model accepts: no forced
  tool choice on Claude Sonnet 5.5; no sampling parameters, thinking budget or
  prefill on either model.
- **BR-03** The real Worker's AI path can run end to end locally with no account,
  no key and no billable request, and the stand-in can never reach a non-loopback
  address.
- **BR-04** The release manifest requests INTERNET (and nothing else); app data is
  excluded from cloud backup and device transfer.
- **BR-05** Plain HTTP is allowed only in development builds and only to loopback
  and the emulator's host alias.
- **BR-06** A build without a server address says "not configured", never "no
  connection", and sends nothing.
- **BR-07** The home screen has no element that advertises a missing feature, and
  its title does not repeat an action.
- **BR-08** No release build contains FR-28 or FR-30 routes, keys, channels,
  destinations or synthetic data (re-checked on a release APK).
- **BR-09** Every finding, decision and remaining owner action is recorded.
- **BR-10** A release build sends to `https://` addresses only, enforced by the
  app itself (Dart's HTTP client does not consult Android's network config); a
  development build may also use `http://` to loopback and the emulator alias.

## Success criteria

- **SC-01** The live device test passes in both languages against the real local
  Worker, including the refusal fallback, "unknown", schema rejection, provider
  error and progress view.
- **SC-02** `flutter analyze` is clean; `flutter test`, the server suite and the
  existing device journeys pass.
- **SC-03** The release APK check finds 0 violations. The app's own manifest
  requests INTERNET only; the merged manifest adds only ACCESS_NETWORK_STATE
  (connectivity plugin) and an app-private receiver permission, none dangerous.
  Given an `http://` address, a release build sends nothing.
- **SC-04** A test APK exists outside Git, with its SHA-256, and the phone
  procedure needs no public exposure of the development server.

## Assumptions

- The Anthropic model ids and request rules are those the claude-api reference
  documents for Claude Haiku 5.5 and Claude Sonnet 5.5 (cached 2026-11-03); the
  stand-in enforces them, but only a real request can confirm them (owner action).
- The profile build type is derived from debug (Flutter Gradle plugin,
  `initWith(debug)`), so it is debuggable and debug-signed and cannot be
  distributed.
