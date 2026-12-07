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
3. Run the app with the same define. Paste a message that contains a link, then:
   - open the summary from the AI flow. The AI section shows **unavailable (not set up
     on this server)**;
   - run the link check from the summary. Confirm that only the addresses are listed,
     then confirm the send. The link section fills in with real FR-24 evidence and
     recommendations.

## Expected

- One section per check, each with a status. There is no overall verdict.
- The level appears only in the AI section.
- Leaving the summary clears it.
