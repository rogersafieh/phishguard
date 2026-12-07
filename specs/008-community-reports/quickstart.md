# Quickstart: validating Feature 008

## Automated

```sh
flutter analyze
flutter test test/unit/settings test/widget/settings test/unit/content_direction_test.dart   # FR-29
flutter test test/unit/community test/widget/community                                       # FR-28
flutter test                                                                                 # regression
flutter test integration_test/language_switch_flow_test.dart -d emulator-5556
flutter test integration_test/community_report_flow_test.dart -d emulator-5556 --dart-define=COMMUNITY_REPORTS_DEV=true
```

## By hand (development build only)

```sh
flutter run -d emulator-5556 --dart-define=COMMUNITY_REPORTS_DEV=true
```

S01 shows "Report a scam (development build)". Paste a synthetic message, for example:

```text
שלום דנה, החבילה שלך מעוכבת. לתשלום מכס של 12.90 ש"ח: https://parcel-il.example/pay/8812345?id=556 קוד אימות 482913. לבירורים 050-0000123
```

Review, toggle the phone, edit, confirm, submit. Then open the moderation tool: review
as Reviewer A, verify as Reviewer B with a synthetic citation.

A release build (`flutter build apk --release`, with or without the define) has no entry.

## Screenshots

Add `--dart-define=COMMUNITY_SHOTS=true` to the device test. It prints
`COMMUNITY_SHOT:<name>` and holds each view. Screenshots are kept outside Git, under
`%LOCALAPPDATA%\phishguard-screenshots\008-community-reports\`.

## Expected

- No report without the ticked confirmation.
- No removed always-removed value after the write step.
- Tiers by word and icon.
- No tier change from counts.
- The language follows the switch, and survives a restart.
