# Feature Specification: Check history (S04) and history settings (S06)

**Feature Branch**: `012-check-history`

**Created**: 2026-12-16

**Status**: Draft. Awaiting project-owner review before planning.

**Responsible student**: Fares Elias (specification and implementation).

**Covers**: FR-01 (saved-report count on Home), FR-13 (save a valid report automatically
when saving is on), FR-14 (list, filter and open saved reports offline), FR-15 (delete one
report or all reports), FR-17 (Settings: turn saving off, delete history, explain what
leaves the device), US-04, screen S04 (History) and the history part of screen S06
(Settings & Privacy), NFR-03 (history opens quickly), NFR-07 (deletion within 2 seconds,
nothing recoverable), NFR-13 (no active links from suspicious content).

**Constitution**: Touches II (privacy first: the user controls saving and deletion),
IV (no false certainty in saved reports), V (Hebrew first, accessibility), VI (data
minimisation and local-only retention: masked findings, no source text or image,
30-day retention, excluded from cloud backup) and VIII (S04 and the S06 history controls
are MVP screens). No PRD amendment is needed: every requirement here is already in the
PRD (§7, §8, §10, §11). History free-text search (FR-20) stays post-MVP and is out of
scope.

**Input**: User description: "Check history: let users see the reports of the checks
they made, filter them, open them without a network, and delete them, with the privacy
controls the PRD requires."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - My finished checks are kept on this phone (Priority: P1)

A user checks a suspicious message (pasted, shared into the app, or read from a
screenshot) and gets a valid report. With saving on, which is the default, the report is
kept on this phone automatically, and the Home screen shows how many reports are saved.
The saved report holds only the outcome of the check: the risk level, the short summary,
the recommended actions, the stated limitations, the time of the check, the type of input,
and findings whose evidence is masked. It never holds the original message text or the
picture.

**Why this priority**: Nothing else in this feature works without saved reports, and it
is the PRD's "Must" requirement FR-13.

**Independent Test**: Complete one check with saving on, close and reopen the app, and see
the Home count go from 0 to 1. Inspect what was saved and confirm that neither the message
text nor the picture is in it.

**Acceptance Scenarios**:

1. **Given** saving is on and no reports are saved, **When** a check finishes with a valid
   report, **Then** the report is saved and the Home screen shows 1 saved report.
2. **Given** a check fails (network error, timeout or invalid answer), **When** the user
   sees the "check not completed" message, **Then** nothing is saved and the count does
   not change.
3. **Given** a saved report, **When** its contents are examined, **Then** it contains no
   original message text, no picture and no unmasked personal detail (phone numbers,
   card numbers, ID numbers, email addresses, full links).
4. **Given** the user opens the app for the first time, **When** they reach Home,
   **Then** they see a short explanation that reports are saved on this phone only and
   how to turn saving off.

---

### User Story 2 - Find and reopen a past report, even offline (Priority: P1)

A user wants to look again at a message they checked a few days ago. They open History
from Home, see their reports newest first, narrow the list by risk level and date range,
and open one. It opens without a network connection and shows the original time of the
check.

**Why this priority**: This is the core of US-04 and screen S04, and the reason users
keep reports at all.

**Independent Test**: Save three reports with different risk levels, turn on airplane
mode, open History, filter by "high" and by a date range, and open the remaining report.

**Acceptance Scenarios**:

1. **Given** saved reports, **When** the user opens History, **Then** the reports are
   listed newest first, each showing its date, its risk level in words and with a symbol
   (not colour alone), and its short summary.
2. **Given** saved reports and no network, **When** the user filters by risk level and
   date range, **Then** only matching reports are shown, and each can be opened.
3. **Given** a filter that matches nothing, **When** it is applied, **Then** the user sees
   a "no reports match this filter" message with a way to clear the filter.
4. **Given** no saved reports, **When** the user opens History, **Then** they see an empty
   state that explains reports appear here after a check.
5. **Given** a saved report is opened, **When** it is displayed, **Then** it shows the
   original check time, says it is a saved report, and offers no way to re-run the
   analysis without the user entering the message again.
6. **Given** a saved report whose findings mention a link, **When** it is displayed,
   **Then** no link from the suspicious content is tappable or opens anything.

---

### User Story 3 - Delete one report or all of them (Priority: P2)

A user wants a report gone, or wants to clear everything. They delete one report from
History, or all reports, after confirming. The deleted reports and all their findings
disappear and do not come back after the app restarts.

**Why this priority**: Required by FR-15 and NFR-07. It gives users control over what is
kept on their phone (Constitution II and VI).

**Independent Test**: Save two reports, delete one (confirm), restart the app, and see
only the other. Delete all (confirm), restart, and see the empty state and a Home count
of 0.

**Acceptance Scenarios**:

1. **Given** a saved report, **When** the user chooses delete and confirms, **Then** the
   report and its findings are removed within 2 seconds, the Home count drops by one,
   and the report does not reappear after restarting the app.
2. **Given** the delete confirmation, **When** the user cancels, **Then** nothing is
   deleted.
3. **Given** several saved reports, **When** the user chooses "delete all" and confirms,
   **Then** every report and finding is removed and History shows the empty state.

---

### User Story 4 - Control saving in Settings & Privacy (Priority: P2)

A user who prefers nothing to be kept opens Settings & Privacy and turns saving off.
New checks are then shown only for the current session. Turning saving off does not
silently delete existing reports. The same screen lets them delete all history and read
a plain explanation of what is sent to the cloud and what stays on the phone.

**Why this priority**: Required by FR-17 and Constitution II ("Settings MUST let the user
disable history saving and delete all local reports").

**Independent Test**: Turn saving off, complete a check, see the report on screen, then
see that the Home count and History are unchanged. Turn saving back on and the next
check is saved.

**Acceptance Scenarios**:

1. **Given** saving is off, **When** a check finishes, **Then** the report is shown in the
   current session only, and the Home count does not change.
2. **Given** saved reports exist, **When** the user turns saving off, **Then** the existing
   reports stay, unless the user separately chooses and confirms "delete all history".
3. **Given** Settings & Privacy is open, **When** the user reads the explanation, **Then**
   it states in plain Hebrew (and English when that language is chosen) that only text the
   user approves is sent for analysis, pictures are read on the phone, and saved reports
   stay on this phone only.
4. **Given** the saving setting has been changed, **When** the app restarts, **Then** the
   setting is kept.

---

### User Story 5 - Old reports expire by themselves (Priority: P3)

Reports are not kept forever. A report older than 30 days is removed the next time the
app opens or a new report is saved.

**Why this priority**: Required by the PRD's retention policy and Constitution VI, but it
only affects users after a month of use.

**Independent Test**: With a report dated 31 days ago, open the app and see it gone from
History and the Home count.

**Acceptance Scenarios**:

1. **Given** a saved report older than 30 days, **When** the app opens, **Then** that
   report and its findings are removed before History or the Home count is shown.
2. **Given** a saved report older than 30 days, **When** a new report is saved, **Then**
   the expired one is removed at the same time.
3. **Given** the app is closed, **When** a report passes 30 days, **Then** no background
   task runs; the removal happens on the next open or save.

---

### Edge Cases

- Saving fails (for example, the phone's storage is full): the report is still shown for
  the current session, and the user sees a plain message that it could not be saved.
- The user deletes a report while it is open: the report closes and History updates.
- Hundreds of reports: History still opens quickly (see SC-003).
- The phone's clock changes: retention uses the stored check time; a report dated in the
  future is treated as new, not deleted.
- The interface language is switched: saved reports keep the language they were written
  in; History's own labels follow the current language.
- The app is uninstalled: all saved reports are removed with it, and none are restored
  from a cloud backup on reinstall.

## Requirements *(mandatory)*

### Functional Requirements

**Saving**

- **FR-001**: When saving is on, the system MUST save each valid report automatically
  when the check finishes. Failed or incomplete checks MUST NOT be saved. (PRD FR-13)
- **FR-002**: A saved report MUST contain only: check time, input type (pasted, shared or
  screenshot), risk level, summary, recommended actions, limitations, the model and
  policy versions, and findings with masked evidence. It MUST NOT contain the original
  message text, the picture, or any unmasked personal detail. (PRD FR-13, §11;
  Constitution VI)
- **FR-003**: Saving MUST be on by default, and the first launch MUST explain this and how
  to turn it off. (PRD §11)
- **FR-004**: Saved reports MUST stay on this phone only: no account, no sync, and no
  cloud backup. (Constitution VI)
- **FR-005**: Saved reports MUST be protected so that other apps, and someone copying the
  app's files off the phone, cannot read them. (Constitution VI)

**Viewing**

- **FR-006**: Home MUST show the number of saved reports and an entry to History.
  (PRD FR-01)
- **FR-007**: History MUST list reports newest first, with date, risk level in words and
  a symbol, and summary. (PRD FR-14, §10)
- **FR-008**: Users MUST be able to filter History by risk level and by date range, and to
  clear the filters. (PRD FR-14)
- **FR-009**: Saved reports MUST open without a network connection and show the original
  check time. (PRD FR-14)
- **FR-010**: Saved reports MUST NOT offer re-analysis without the user entering the
  message again. (PRD §11)
- **FR-011**: No link from suspicious content may be active anywhere in History or a saved
  report. (PRD NFR-13)

**Deleting and retention**

- **FR-012**: Users MUST be able to delete one report, or all reports, after an explicit
  confirmation. Deletion MUST remove the report and all its findings within 2 seconds and
  MUST NOT be recoverable after a restart. (PRD FR-15, NFR-07)
- **FR-013**: Reports older than 30 days MUST be removed on every app open and every new
  save, with no background task. (PRD §11; Constitution VI)

**Settings & Privacy**

- **FR-014**: Settings & Privacy MUST let users turn saving on or off. Turning it off MUST
  NOT delete existing reports without a separate, confirmed "delete all". (PRD FR-17)
- **FR-015**: Settings & Privacy MUST offer "delete all history" with its own
  confirmation. (PRD FR-17, §10)
- **FR-016**: Settings & Privacy MUST explain in plain language what is sent off the phone
  and what is kept on it. (PRD FR-17)
- **FR-017**: The saving setting MUST persist across restarts.

**Quality**

- **FR-018**: All new screens and messages MUST be Hebrew first (right to left), with the
  English switch from feature 008, and MUST meet the accessibility rules: text up to 200%
  without hidden content, labels for every control, correct TalkBack order. (Constitution
  V; PRD NFR-08, NFR-09)
- **FR-019**: Report content MUST NOT appear in logs or error reports. (PRD NFR-07)

### Key Entities

- **Saved report**: the outcome of one completed check. Holds the check time, input type,
  risk level, summary, recommended actions, limitations, and model and policy versions.
  Never holds the original text or picture. Expires after 30 days. (PRD §11 ScanRecord)
- **Finding**: one reason within a saved report: category, explanation and a short masked
  evidence snippet. Deleted together with its report. (PRD §11 Finding)
- **Settings**: a single on-phone record holding whether saving is on. (PRD §11 Settings,
  `saveHistory`)

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: After a completed check with saving on, the report appears in History and in
  the Home count without any extra step.
- **SC-002**: A search of everything the app stores, after checking a message containing a
  test ID number and phone number, finds zero copies of the original text and zero
  unmasked copies of those details.
- **SC-003**: Opening History with 100 saved reports takes under 2 seconds in at least 19
  of 20 attempts, with no network. (PRD NFR-03)
- **SC-004**: A deleted report is gone within 2 seconds and is still gone after a restart,
  in 100% of test attempts. (PRD NFR-07)
- **SC-005**: A report older than 30 days is never shown after the next app open.
- **SC-006**: After uninstalling and reinstalling the app, History is empty.
- **SC-007**: All S04 and S06 history screens pass a TalkBack walkthrough and a 200% font
  check with nothing hidden.

## Assumptions

- "Valid report" means the same as in feature 001: a report produced from a correctly
  validated analysis answer. Link-check-only results (features 003–004) are not saved in
  this feature.
- Findings are already masked by the existing redaction before they reach the report; this
  feature does not add new masking rules, but SC-002 verifies the result.
- The interface-language switch from feature 008 already exists and is reused.
- The target is Android 10+ as in the rest of the MVP (PRD §12); iOS is out of scope.
- History free-text search (FR-20), statistics (FR-21) and the chat (FR-19) are post-MVP
  and are not built here, not even as inactive buttons (Constitution VIII).
