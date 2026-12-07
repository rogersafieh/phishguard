# UI contract: official reference verification (Feature 009)

Development builds with `OFFICIAL_REFERENCES_DEV` (or the dev entry point) only.

## Routes

| Route | Screen | `extra` |
|---|---|---|
| `/references` | S08a: find reference numbers | none |
| `/references/detail` | S08b: reference detail | `ReferenceDetailArgs(finding, sourceText)` |

Both routes are added only under `if (officialReferences && !kReleaseMode)`.

## Keys

| Key | Where | What |
|---|---|---|
| `references-dev-entry` | S01 | opens S08a |
| `references-input` | S08a | text field: a message or a number |
| `references-find` | S08a | finds numbers in the field |
| `references-none` | S08a, card | "no reference number found" with "says nothing either way" |
| `reference-item-<i>` | S08a, card | one finding: kind, organisation, value, format |
| `reference-open-<i>` | S08a, card | opens S08b for finding *i* |
| `evidence-section-references` | S03b | the development card |
| `reference-detail-value` | S08b | the number, isolated |
| `reference-state-extracted` | S08b | state 1 |
| `reference-state-format` | S08b | state 2 |
| `reference-state-verification` | S08b | state 3, 4 or 5 |
| `reference-rules` | S08b, S08a, card | both rules |
| `reference-official-host` | S08b | the listed address, isolated |
| `reference-message-hosts` | S08b | the message's link hosts, inert, isolated |
| `reference-copy` | S08b | copies the number |
| `reference-open-official` | S08b | opens the confirmation |
| `reference-handoff-confirm` | dialog | opens the listed address |
| `reference-handoff-cancel` | dialog | closes, nothing opened |
| `reference-handoff-failed` | S08b | the address to type, when opening failed |
| `reference-check` | S08b | runs the development verifier (only if it offers a check) |
| `reference-synthetic-banner` | S08b | "development mock, synthetic records only" |

## Invariants

1. No surface shows a level, score or verdict for a reference, or combines one with
   another check.
2. State 5's wording ("{org} has a record") is used only for a record with
   `authorisedIntegration` provenance from a non-synthetic verifier.
3. Every surface with a reference shows `reference-rules`.
4. The handoff passes only a destination id. The address opened carries no query,
   fragment or value from the message.
5. The message's hosts have no tap handler and no recogniser.
6. Copy, handoff and check each run only from their own tap.
7. Nothing is persisted or logged; leaving the screen discards findings and outcomes.
8. The FR-27 summary's released sections, overview and recommendations are unchanged
   by the card.

## Platform channel

`phishguard/official_site`, method `open`, arguments `{ "id": String }`, result `bool`.
The Android side opens only ids in its own map, and only in a debuggable build.
