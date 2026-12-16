# Quickstart: Check history (012)

## Run

Follow the repository README ("Run it") to start the AI stand-in and the Worker, then:

```sh
flutter pub get
flutter analyze
flutter test
adb reverse tcp:8787 tcp:8787
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8787
```

## Manual checks (Android emulator or device)

| # | Steps | Expected | Spec |
|---|-------|----------|------|
| H1 | Fresh install, open the app. | First-launch card explains saving is on. Home shows 0 saved reports. | FR-003, FR-006 |
| H2 | Paste a message, approve, wait for the report, go back Home. | Home shows 1. | US1, FR-001 |
| H3 | Turn on airplane mode, force-stop the network check, open History. | The report is listed and opens, showing its original time. | US2, FR-009 |
| H4 | Do two more checks (aim for different levels). Filter by one level, then a date range, then clear. | Only matching rows; clear restores all. | FR-008 |
| H5 | Filter to something that matches nothing. | "No reports match" + Clear filters. | US2-3 |
| H6 | Open a saved report about a message containing a link. | The link isn't shown as a hostname and nothing is tappable. | FR-011, R5 |
| H7 | Delete one report: cancel, then confirm. Restart the app. | Cancel keeps it; confirm removes it; still gone after restart. | FR-012 |
| H8 | Settings → turn saving off. Do a check. | Report shown, Home count unchanged, existing reports still there. | US4 |
| H9 | Restart the app. | Saving still off. | FR-017 |
| H10 | Settings → Delete all history → confirm. | History empty, count 0. | FR-015 |
| H11 | Check a message containing `050-1234567` and `israel@example.com`. Open the saved report. | Phone and email are masked. | FR-002, SC-002 |
| H12 | Uninstall and reinstall. | History is empty. | SC-006 |

Retention (30 days) is covered by unit tests with a fixed clock; it can't reasonably be
checked by hand.
