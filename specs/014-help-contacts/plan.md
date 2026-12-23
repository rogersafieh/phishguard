# Implementation Plan: Help and emergency contacts (S09)

**Branch**: `014-help-contacts` | **Date**: 2026-12-23 | **Spec**: [spec.md](spec.md)

## Summary

A static, offline help screen with the after-a-scam steps and the official numbers,
plus one trusted contact kept in SharedPreferences. Numbers open the dialler through
a small platform channel, `phishguard/dialer`, following the pattern of the existing
`phishguard/official_site` channel.

## Technical Context

- **Dependencies**: none new. `shared_preferences` is already used (FR-29).
- **Platform**: Android `Intent.ACTION_DIAL` with a `tel:` URI; no permission.
- **Testing**: unit tests for validation and storage, widget tests with a fake dialler.

## Constitution Check

| Principle | Status |
|---|---|
| I. PRD traceability | FR-32 via PRD Amendment 009 |
| II. Privacy first | No network; the dialler is opened only by the user's tap |
| VI. Data minimisation | One optional contact, on the phone, deletable; recorded in the spec's Privacy section |
| VII. Tests | Unit and widget tests; the channel is behind an interface |
| VIII. Scope | Added to VIII by constitution v2.8.0 |

## Design

- `lib/domain/help/help_content.dart`: official contacts and steps.
- `lib/domain/help/trusted_contact.dart`: the value and phone validation.
- `lib/data/help/dialer.dart`: `Dialer` interface and `PlatformDialer`.
- `lib/data/help/trusted_contact_store.dart`: SharedPreferences store.
- `lib/features/help/help_providers.dart` and `help_screen.dart`.
- `MainActivity.kt`: `phishguard/dialer` channel; refuses anything that is not a
  plain phone number.
- Route `/help`; Home entry in the "Learn and get help" section.

## Complexity Tracking

None.
