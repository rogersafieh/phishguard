# Quickstart: validating Feature 009

## Automated

```sh
flutter analyze
flutter test test/unit/bidi_display_test.dart                    # NFR-14 display fix
flutter test test/unit/references test/widget/references          # FR-30
flutter test                                                      # regression
flutter test integration_test/reference_check_flow_test.dart -d emulator-5556
```

## By hand (development build only)

```sh
flutter run -d emulator-5556 -t dev/references/main.dart                      # with the synthetic verifiers
flutter run -d emulator-5556 --dart-define=OFFICIAL_REFERENCES_DEV=true       # the app itself: no verifier
```

S01 shows "Check a reference number (development)". Paste a synthetic message, for
example:

```text
דואר ישראל: החבילה RR 123 456 785 ZZ ממתינה לתשלום מכס. לתשלום: https://parcel-il.example/pay
```

```text
משטרת ישראל: נרשם לחובתך דוח תנועה מספר 99900012345. לתשלום: https://police-fines.example
```

Open a number:
1. See the five states and both rules.
2. Copy the number.
3. Open the official site through the confirmation.
4. With the development entry point, check with the synthetic verifier.

The same numbers appear in the "What the checks found" summary of a check, as the
development card.

## Expected

- The S10 number matches, with its check digit. The fine number has no documented
  format.
- "Not checked with {org}" until a check. With no verifier, "not available: no
  authorised connection".
- A synthetic record never says "{org} has a record".
- The handoff opens exactly the listed address, and nothing from the message.
- A release build has no entry, route or card.

## Screenshots

Add `--dart-define=REFERENCE_SHOTS=true` to the device test. It prints
`REFERENCE_SHOT:<name>` and holds each view. Screenshots are kept outside Git, under
`%LOCALAPPDATA%\phishguard-screenshots\009-official-references\`.

## Results (2026-12-08, emulator-5556)

| Check | Result |
|---|---|
| `flutter analyze` | No issues |
| `flutter test` | 1,137 passed (1,056 at Feature 008) |
| `reference_check_flow_test.dart` | 3 of 3: the Hebrew journey, the English journey, and the real channel |
| Real handoff | Android recorded `act=VIEW cat=[BROWSABLE] dat=https://www.israelpost.co.il/` in Chrome. Unknown ids, a message link passed as an id, and a missing id were refused |
| `community_report_flow_test.dart` (re-shot after the display fix) | 2 of 2 |
| `language_switch_flow_test`, `evidence_summary_flow_test`, `link_check_flow_test` | 1 of 1, 2 of 2, 8 of 8 |
| `paste_to_report_flow_test.dart` | In the combined run, 3 of the 6 redacted-OTP tests (T093) failed: the confirm tap sent nothing. Run alone twice, it passed 19 of 19 both times. Feature 009 changes nothing in that flow. Recorded as an intermittent failure when the file runs after others in one session |
| Release APK built with `OFFICIAL_REFERENCES_DEV=true` and `COMMUNITY_REPORTS_DEV=true` | `libapp.so` (arm64, armv7, x86_64): none of the FR-30 or FR-28 routes, keys, channel, destinations or synthetic numbers. Strings from released screens were found, so the search works |

The Kotlin destination list is in every build's Android code. A release build is not
debuggable, so the Android side refuses every id.

Screenshots: `%LOCALAPPDATA%\phishguard-screenshots\009-official-references\`
(`flow/`, 27 PNGs; `fr28-after-bidi-fix/`, 32 PNGs; README and SHA256SUMS).
