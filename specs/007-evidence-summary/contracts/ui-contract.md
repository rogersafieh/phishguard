# UI contract: S03b "What the checks found" (`/evidence`)

## Routes

| Route | Opened by | Argument (`extra`) |
|---|---|---|
| `/evidence` | S03 report, done or failed ("See all the evidence"); FR-24 findings ("See all the evidence") | `EvidenceOpening(subject, aiRequestId?, linkRequestId?, linkSentWholeText)` |
| `/evidence/link-consent` | the summary's "Run the link check" | the subject text; pops with `LinkRunStarted` or `null` |
| `/consent?returnTo=evidence` | the summary's "Run the AI analysis" | none (reads the input text); pops with `AiRunStarted` or `null` |

## Keys (for tests)

- `evidence-status-<kind>`: a status row in the overview.
- `evidence-section-<kind>`: a section card. `<kind>` is `aiAnalysis` or `linkStructure`.
- `evidence-run-<kind>`: the run or retry button.
- `evidence-synthetic-label`: the synthetic label (harness only).
- `evidence-recommendation-<n>`: a recommendation.
- `evidence-open`: the entry button on the report and the FR-24 findings.
- `evidence-already-responded`, `evidence-home`: actions.
- `link-run-confirm`, `link-run-cancel`: the link confirmation.

## Invariants (each is a widget test)

1. There is no overall level, score, percentage or verdict. `RiskLevelBadge` appears
   only inside `evidence-section-aiAnalysis`.
2. Every section shows a status word and an icon. Every evidence item shows a class word
   and an icon.
3. A `done` section shows provenance (name, where, versions, time) and its scope line.
4. Hosts and domains are plain `Text` with FSI…PDI isolation, and nothing is tappable
   except the buttons.
5. No transmission happens before `link-run-confirm` or the consent step's confirm
   button.
6. The app bar title is not "report" (`דוח`) in either language.
7. The independent-verification recommendation is always present, and every
   recommendation shows its basis.
