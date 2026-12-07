# Feature Specification: Evidence-based summary of checks

**Feature Branch**: `007-evidence-summary`

**Created**: 2026-12-07

**Status**: Draft. Governed by PRD Amendment 005 (FR-27, authorised 2026-12-07) and
constitution v2.5.0.

**Input**: User description: "Feature 007: Evidence-based summary of checks (FR-27). For a
text the user checked, show one screen 'What the checks found' that lists each released
check as its own section, with status, classified evidence, provenance and limitations.
No combined score, level or verdict. Offer to run missing checks, each with its own
consent. Practical, evidence-based recommendations. FR-25 and FR-26 stay hidden. Synthetic
evidence only in development tools, always labelled. Nothing saved."

**Owner decisions (2026-12-07, final):**

1. Amendment 005 (FR-27) is authorised.
2. No combined risk score or verdict.
3. The summary offers missing available checks, each with separate consent.
4. No saved reports or history.
5. Recommendations are practical and evidence-based.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See what every check found, in one place (Priority: P1)

A user has run one check on a suspicious message: either the AI analysis, or the link
check on a link from it. From that result they open "What the checks found" and see one
section per released check. Each section shows:

- whether the check ran;
- what it examined;
- what it found, with each item marked as a verified observation, an AI assessment, a
  suspicious indicator or a limitation;
- where and when it ran.

The AI's risk level appears only inside the AI section, as that check's assessment.
Nothing on the screen merges the checks into one verdict.

**Why this priority**: today each check's result is on its own screen, so users cannot
tell what was checked and what was not. This is the core of FR-27.

**Independent Test**: complete an AI analysis (stubbed service), open the summary, and
confirm two sections: the AI one done with its level, and the link check "not
performed". Confirm there is no overall level, score or verdict anywhere.

**Acceptance Scenarios**:

1. **Given** an AI analysis has completed, **When** the user opens the summary from the
   report, **Then** the AI section shows the level (word and icon), the reasons as AI
   assessments, the limitations, and the provenance (model and policy version, the
   project server, the time).
2. **Given** a link check has completed, **When** the user opens the summary from the
   findings, **Then** the link section shows:
   - each link's real domain as a verified observation;
   - indicators as suspicious indicators;
   - neutral facts as verified observations;
   - gaps (including "nothing suspicious found") as limitations;
   - the engine and policy version.
   It shows no risk level.
3. **Given** any combination of section states, **When** the summary is shown, **Then**
   no score, percentage, combined level, colour verdict or wording such as "safe" or
   "confirmed" appears outside the AI section's own level.
4. **Given** a check has not run, **When** the summary is shown, **Then** its section
   says "not performed" and never shows an empty or clean result.

---

### User Story 2 - Run a missing check, with its own consent (Priority: P1)

From the summary, the user can run a released check that has not been performed on this
text. Each check asks for its own confirmation before anything is sent:

- **Link check:** the confirmation lists exactly the web addresses that will be sent
  (only the addresses found in the text, never the whole message) and the service they
  go to.
- **AI analysis:** uses the existing confirmation screen, where the text can still be
  edited before sending.

When the check finishes, its section in the summary fills in.

**Why this priority**: owner decision 3. It turns a single check into a complete picture
without bundling consent.

**Independent Test**: from a summary with the link check not performed, open its
confirmation and check that it shows the addresses only. Confirm, and the section
becomes done. Cancel instead, and nothing is sent.

**Acceptance Scenarios**:

1. **Given** the text contains web addresses and the link check has not run, **When**
   the user taps "Run the link check", **Then** a confirmation shows those addresses as
   plain, non-clickable text, the destination service and the path-and-parameters
   warning, and nothing is sent until they confirm.
2. **Given** the link confirmation, **When** the user cancels, **Then** they return to
   the summary and nothing has been sent.
3. **Given** the text contains no web address, **When** the summary is shown, **Then**
   the link section says the check is not applicable (no address found) and offers
   nothing to send.
4. **Given** the AI analysis has not run, **When** the user taps "Run the AI analysis",
   **Then** the existing confirmation screen opens with the text. After confirmation the
   user returns to the summary, where the AI section is running and then done.
5. **Given** the device is offline, **When** a check is not performed, **Then** its run
   action is disabled and the summary says the check needs a connection.

---

### User Story 3 - Practical next steps, each tied to evidence (Priority: P2)

Below the sections, the user sees short, practical recommendations. Each one says which
evidence it rests on, for example "Because: the link check found a shortened link". An
independent-verification step is always present. Recommendations the AI analysis made
are listed under the AI's name.

**Why this priority**: owner decision 5. Evidence alone does not tell a non-technical
user what to do.

**Independent Test**: feed fixed results into the summary and check that each expected
recommendation appears with its basis, that the independent-verification step is always
present, and that no recommendation suggests the message is safe.

**Acceptance Scenarios**:

1. **Given** any summary, **Then** the recommendations include independent verification
   through a channel the user already knows.
2. **Given** the link check found a shortened link, an unencrypted address, or a
   suspicious indicator, **Then** a matching recommendation appears with that finding
   named as its basis.
3. **Given** the AI analysis gave reasons in the credential-request or payment-request
   category, **Then** the matching recommendation (never share codes or passwords; do
   not pay from a message) appears with the AI analysis as its basis.
4. **Given** no check found anything, **Then** the recommendations still include
   independent verification and say that nothing found does not mean nothing is there.

---

### User Story 4 - Honest unavailable states (Priority: P2)

When a check could not run, its section says why: no connection, the service is not set
up, the service failed, or the check limit was reached. Where a retry is possible, it is
offered, and it asks for consent again.

**Why this priority**: a failed or unconfigured check must never look like a clean result
(Constitution IV, FR-12).

**Independent Test**: stub each failure and check the section's wording and whether a
retry is offered.

**Acceptance Scenarios**:

1. **Given** the AI service reports that it is not configured, **Then** the AI section
   says the analysis is unavailable on this server, shows no level and offers no retry.
2. **Given** a network failure, **Then** the section says the check did not complete and
   offers to try again with a new consent.

---

### User Story 5 - Synthetic evidence is always labelled (development only) (Priority: P3)

In the development harness, a documented-pattern result from the synthetic pack can be
shown using the same section design, always under a visible label saying the data is
synthetic and not real. Nothing of this appears in the app build.

**Why this priority**: owner instruction, "never display synthetic intelligence as
genuine". It also exercises the shared section design with a third kind of evidence.

**Independent Test**: harness widget test. The section carries the synthetic label in
both languages, and the app's hidden-capability checks still pass.

**Acceptance Scenarios**:

1. **Given** a synthetic-pack finding in the harness, **Then** its section shows the
   synthetic label above its evidence.
2. **Given** the app build, **Then** no screen, route or string mentions
   documented-pattern or threat-intelligence checks.

### Edge Cases

- **The analysed text was edited:** the user edits the text in the AI confirmation before
  sending. The AI section then says the AI analysed the edited text.
- **Too many addresses:** the text has more web addresses than the link check accepts,
  or they exceed its length limit. Only the first addresses that fit are sent, and the
  confirmation says that some were left out.
- **The user leaves:** the summary and its results are cleared. Returning later shows
  nothing from before.
- **A check is already running elsewhere:** the run action is disabled until it ends.
- **A finding code the app does not recognise:** it is shown as a limitation with its
  code, never dropped.
- **A link check that found no usable address:** shown as a limitation ("nothing could
  be checked"), not as a clean result.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-27-01**: The app MUST offer the summary from the AI report screen and from the
  link-check findings screen, for the text that check examined.
- **FR-27-02**: The summary MUST show one section per released check (today: AI message
  analysis and link structure check), each with exactly one status: done, running, not
  performed, unavailable (with reason) or not applicable (with reason).
- **FR-27-03**: Every evidence item MUST carry one class: verified observation, AI
  assessment, suspicious indicator or limitation. Each class has its own word and icon,
  never colour alone.
- **FR-27-04**: Every done section MUST show provenance: the check's name, where it ran,
  the engine or model version, the policy version and the time. It MUST also show the
  check's limitations, and a line on what the check examines and does not examine.
- **FR-27-05**: The summary MUST NOT show a combined score, level, count-based rating or
  verdict. The risk level MUST appear only inside the AI section, labelled as the AI
  analysis's assessment.
- **FR-27-06**: For each released check that has not run on the text, the summary MUST
  offer to run it. Each run MUST require its own explicit confirmation, showing exactly
  what is sent and to which service.
- **FR-27-07**: The link check started from the summary MUST send only the web addresses
  found in the text, within the link check's length limit, and MUST say when some were
  left out.
- **FR-27-08**: The summary MUST show evidence-based recommendations. Each names its
  basis. Independent verification is always included. None states or implies safety.
- **FR-27-09**: Unavailable checks MUST state the reason, MUST offer a retry only where
  one can succeed, and every retry MUST require a new confirmation.
- **FR-27-10**: FR-25 and FR-26 MUST NOT appear in the app in any form.
- **FR-27-11**: Any section built from synthetic data MUST display a "synthetic, not real"
  label. Synthetic data MUST NOT reach the app build.
- **FR-27-12**: The summary MUST NOT be saved. It MUST be cleared when the user leaves
  the flow, and it MUST NOT be titled a report.
- **FR-27-13**: All web addresses and hosts MUST be inert text, isolated for
  bidirectional display (NFR-13, NFR-14).
- **FR-27-14**: The summary MUST work in Hebrew (right to left, primary) and English, and
  MUST meet NFR-08 and NFR-09: 200% text, 48 px targets, labels for TalkBack, and
  meaning never by colour alone.
- **FR-27-15**: Existing flows (FR-02 report, FR-24 findings, consent behaviour) MUST
  keep their behaviour.

### Key Entities

- **Evidence summary:** the text under examination (memory only) and one section per
  released check.
- **Check section:** the check, its status, the reason for that status, its provenance,
  its evidence items, its limitations and its scope line. For the AI analysis only, it
  also holds the AI level.
- **Evidence item:** its class, its text, an optional inert value (a host or domain), and
  an attention marker.
- **Recommendation:** an action text and its basis (the evidence it rests on, by check).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-27-1**: From an AI report or link findings screen, a user reaches the summary in
  one tap.
- **SC-27-2**: In 100% of section-state combinations tested (each check: done, not
  performed, unavailable, running, not applicable), no combined verdict, score or
  safety wording appears, and every not-run check is labelled as such.
- **SC-27-3**: In 100% of tested runs started from the summary, nothing is transmitted
  before the user confirms. The link run transmits only addresses.
- **SC-27-4**: Every recommendation shown names its basis, and the independent-
  verification step is present in 100% of summaries.
- **SC-27-5**: The complete experience works on the Android emulator in Hebrew and
  English:
  - open the summary from an AI report;
  - run the link check with consent;
  - see it complete;
  - get recommendations;
  - leave and confirm that nothing remains.
- **SC-27-6**: All previously passing tests still pass.

## Assumptions

- The AI analysis and link check services are reachable only in development (stubbed,
  or a local Worker). No production deployment exists or is authorised.
- The app's local link finder recognises addresses that start with `http://` or
  `https://`. Text whose links are written another way is reported as having no address,
  and the user can still use "Check a link" from the home screen.
- The AI reason categories are the server's fixed set (urgency, credential request,
  impersonation, URL structure, payment request, other).
- The summary reuses existing wording for consent, failures and findings wherever it
  exists.
