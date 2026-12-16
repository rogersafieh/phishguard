# Contract: Screens and navigation

| Route | Screen | Reached from |
|-------|--------|--------------|
| `/home` | S01 Home (edited) | App start |
| `/history` | S04 History | Home "History" button |
| `/history/:id` | Saved report | Tapping a History row |
| `/settings` | S06 Settings & Privacy | Home app-bar settings icon |

## S01 Home (changes)
- Shows "N saved reports" and a **History** button (FR-006). The count updates live.
- The existing "results are not saved" notice is replaced: when saving is on, "Reports are
  saved on this phone only"; when off, "Saving is off — new reports are not kept".
- First launch (until dismissed): a card explaining saving is on by default, with a
  "Settings" link and "Got it" (FR-003).
- App bar: language button (existing) + settings icon (labelled).

## S04 History
- Newest first. Row: date and time, risk level word + icon (existing `RiskLevelBadge`),
  first line of the summary/first reason, a delete action.
- Filter bar: risk-level chips (multi-select) and a date-range picker; "clear filters".
- Empty state: "No saved reports yet. Reports appear here after a check."
- No match: "No reports match these filters" + "Clear filters".
- Delete one: confirm dialog → delete → snackbar "Report deleted".
- Overflow menu: "Delete all history" → confirm dialog.
- Footer note: "Saved reports are available offline. The original message is not saved."

## Saved report
- Header "Saved report · <date time>" and input kind.
- Risk level badge, reasons (masked), recommended actions, limitations, link signals as
  plain text. No re-analysis action, no tappable link (FR-010, FR-011).
- Delete button with confirmation.

## S06 Settings & Privacy
- Switch "Save reports on this phone" (FR-014). Turning it off shows: "Existing reports
  are kept. You can delete them below."
- "Delete all history" button with its own confirmation (FR-015).
- Plain explanation (FR-016): what is sent (only text you approve, for analysis), what
  stays (pictures are read on the phone; saved reports stay on this phone, 30 days).
- Language picker (existing) for one place to manage settings.

All strings Hebrew first in `app_he.arb`, English in `app_en.arb`. Every control has a
semantic label; layouts scroll at 200% font.
