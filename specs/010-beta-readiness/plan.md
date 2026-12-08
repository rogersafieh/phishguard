# Implementation plan: Feature 010, Product Integration and Beta Readiness

**Branch**: `010-beta-readiness` | **Date**: 2026-12-08 | **Spec**: [spec.md](spec.md)

## Summary

Feature 010 adds no capability. It makes the released ones (FR-02, FR-23, FR-24,
FR-27, FR-29) work as one product against the real server, closes the defects
that kept them from working outside tests, and prepares everything a closed beta
needs that engineering can do without the owner's accounts.

## Technical context

- **App**: Flutter 3.47.9 / Dart 3.13.7, Riverpod 3, go_router, Dio, ARB l10n
  (Hebrew template). Android only (minSdk 24, targetSdk 36).
- **Server**: Cloudflare Worker `phishguard-proxy` (itty-router, zod,
  `@anthropic-ai/sdk` 1.11.0, wrangler 4.171.1), Durable Objects for the limiters
  and the cost ceiling.
- **Testing**: `flutter test`; `integration_test` on emulator-5556; node:test and
  vitest (workerd) on the server.
- **Constraints**: no paid service, no billable request, no deployment, no push.

## Constitution check

| Principle | How 010 keeps it |
|---|---|
| III HTTPS, no client secrets | Release builds now refuse any non-HTTPS address in the app itself; no key anywhere in the app; the stand-in key is a public placeholder |
| IV No "safe" verdict | No wording or state changed towards a verdict; S10 wording made stricter |
| V Consent | Unchanged: one confirmation per text; the device tests go through the real consent screen |
| VI Local-only, no backup | Backup and device transfer now excluded; nothing new is stored |
| VIII Scope | No new FR; FR-25, FR-26, FR-28, FR-30 stay out of release (checked on a release APK) |
| IX Verified increments | Each change has its own test and local commit; the live tests run against the real Worker |

Result: pass. No gate changes.

## Design

1. **Real Worker, synthetic upstream.** `server/staging/ai-stub` runs the
   production router and provider with the Anthropic SDK's `baseURL` pointed at a
   loopback stand-in. This tests everything except Anthropic itself, with no key.
   The stand-in enforces the documented request rules, so it caught the fallback's
   forced tool choice before any real call could fail on it.
2. **Loopback-only device access.** `adb reverse` instead of binding `0.0.0.0` or
   using a LAN address: nothing is exposed, and one URL (`http://127.0.0.1:8787`)
   works for the emulator and a phone.
3. **Profile build for phones.** AOT like release, but debug-signed and
   debuggable, so the test APK cannot be mistaken for, or published as, a release.
4. **App-level HTTPS rule.** Android's network config is not consulted by Dart's
   HTTP client, so `Env.isAllowedBaseUrl` decides what each build may send to.
5. **Final pre-beta changes (owner's request, 2026-12-08).** The answer language
   follows the app language (`localeHint`, policy 1.1.0). Spend alerts are raised by
   the cost-ceiling object after a decision and never feed back into one, so the
   ceiling and the kill switch are untouched; the object's operations moved to a
   runtime-agnostic module so the wiring is tested in Node. Dev tooling was upgraded
   with targeted overrides, not the forced downgrade `npm audit` proposed.

## Artifacts

- [research.md](research.md): verification, capability audit, AI review, security
  review, beta scope, test record.
- [quickstart.md](quickstart.md): how to run and check everything, including the
  phone procedure, a local key (K), the owner's first real request (R) and spend
  alerts (S).
- `docs/PLAN_ON_DEVICE_OCR.md`: the next capability's plan.
- [tasks.md](tasks.md): what was done, with results.
- `docs/FEATURE_010_BETA_CHECKLIST.md`: the owner's list, updated.
