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
