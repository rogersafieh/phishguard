# Quickstart: validating Feature 007

## Automated

```sh
flutter analyze
flutter test test/unit/evidence test/widget/evidence      # the feature
flutter test                                              # regression
flutter test integration_test/evidence_summary_flow_test.dart -d emulator-5556   # device, stubbed APIs
```

## Against the real local Worker (no AI key; no external request)

1. In `server/`, run `npx wrangler dev --port 8787 --ip 0.0.0.0` with `.dev.vars`
   holding an **empty** `ANTHROPIC_API_KEY`. Set `WRANGLER_SEND_METRICS=false`.
2. Run the existing live test:
   `flutter test integration_test/link_check_live_worker_test.dart -d emulator-5556 --dart-define=API_BASE_URL=http://10.0.2.2:8787`.
3. Run the summary against it (both requests real; the AI one is refused with
   NOT_CONFIGURED before any spend):
   `flutter test integration_test/evidence_summary_live_worker_test.dart -d emulator-5556 --dart-define=API_BASE_URL=http://10.0.2.2:8787`.
   Expected: the link section is **done** with real FR-24 evidence; running the AI
   analysis from the summary leaves it **unavailable (not set up on this server)**,
   with no level and no retry.
4. By hand, with the same define: paste a message that contains a link. The report
   fails (not configured); "See all the evidence" opens the summary, where the link
   check is offered. Its confirmation lists only the addresses.

## Screenshots

Add `--dart-define=EVIDENCE_SHOTS=true` to either device test. It prints
`EVIDENCE_SHOT:<name>` at each view and holds it for a few seconds, for
`adb exec-out screencap -p`.

## Expected

- One section per check, each with a status. There is no overall verdict.
- The level appears only in the AI section.
- Leaving the summary clears it.
