# UI contract: FR-29 language control; FR-28 "Report a scam" and the moderation tool

## Routes

| Route | Exists when | Opened by |
|---|---|---|
| `/community/report` | `communityReports` (development flag) | S01 "Report a scam (development build)" |
| `/community/moderation` | same | S01, and the submitted step |
| `/community/moderation/report` | same | a report row in the moderation tool (`extra`: report id) |

With the flag off, none of these routes is registered, and S01 shows no entry.

## Keys (for tests)

- **FR-29:**
  - `language-button`;
  - `language-option-he`, `language-option-en`.
- **S01:**
  - `community-dev-entry`, `community-dev-moderation`.
- **S07a, write:**
  - `report-text`, `report-claimed-sender`;
  - `report-channel-<channel>`, `report-window-<window>`;
  - `report-to-review`.
- **S07b, review:**
  - `report-review-text`;
  - `report-removal-<category>`;
  - `report-keep-<index>`;
  - `report-unresolved`, `report-remove-unresolved`;
  - `report-reset-automatic`;
  - `report-to-confirm`.
- **S07c, confirm:**
  - `report-confirm-text`;
  - `report-consent-box`;
  - `report-submit`, `report-cancel`.
- **S07d, submitted:**
  - `report-submitted-tier`;
  - `report-withdraw`, `report-withdrawn`;
  - `report-refused`;
  - `report-open-moderation`, `report-home`.
- **Moderation:**
  - `moderation-reviewer-a`, `moderation-reviewer-b`;
  - `campaign-<id>`;
  - `moderation-report-<reportId>`;
  - `moderation-review`, `moderation-verify`, `moderation-reject`;
  - dialogs: `moderation-reason-<reason>`, `citation-publisher`, `citation-title`,
    `citation-published`, `citation-retrieved`, `citation-reference`,
    `moderation-reject-note`, `moderation-confirm`;
  - `moderation-outcome` (the recorded or refused message);
  - `moderation-synthetic-<reportId>`;
  - `tier-badge`.

## Invariants (each is a test)

1. No report reaches the queue before `report-submit` with `report-consent-box` ticked.
   Cancel, back and refusal leave the queue unchanged.
2. `report-consent-box` starts unticked on every visit.
3. Always-removed values never appear on any step after S07a, nor in the queue.
4. Every tier is shown by word plus icon (`TrustTierBadge`). Nowhere shows a score,
   percentage, level or "safe".
5. Synthetic reports show the synthetic label on every row and detail.
6. Text, hosts and citations are plain `Text`; hosts are bidi-isolated; nothing is
   tappable except buttons, switches and checkboxes.
7. Verification by the reviewer of the `reviewed` decision is refused, with a message.
8. Adding reports changes counts only, never a tier.
9. With the flag off, the app has no community entry or route.
10. Both languages render every step; RTL for Hebrew and LTR for English; 200% text
    keeps the primary action reachable; guideline checks pass.
