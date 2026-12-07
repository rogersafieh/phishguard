# Feature Specification: Official reference verification (foundation)

**Feature Branch**: `009-official-references`

**Created**: 2026-12-08

**Status**: Draft. Governed by PRD Amendment 007 (FR-30), authorised 2026-12-08 **for
local development, on-device checks and synthetic testing only**, and constitution
v2.7.0.

**Covers**: FR-30 (official reference verification), US-10, S08a and S08b, the reference
section of S03b (FR-27 evidence summary, development builds), and the presentation fix
to NFR-14 for links and redaction placeholders. Touches Constitution II (nothing leaves
the device), III (links from a message are never followed), IV (no false certainty),
V (Hebrew first, accessibility) and VI (nothing persisted).

**Strategic numbering**: Strategic Feature 6, engineering milestone 009
(`docs/FUTURE_RESEARCH.md`, FR-1).

**Input**: owner instruction of 2026-12-08: "Prioritize Israel Post parcel references and
Israel Police traffic fine references. Build on-device extraction of candidate reference
numbers from suspicious messages. Implement organization-specific format validation only
where supported by documented evidence. Do not invent reference formats or checksums.
Build an extensible reference verification architecture for additional organizations.
Provide a safe official-website handoff using independently verified official
destinations, never the URL supplied by a suspicious message. Do not automatically send
reference numbers to external websites. Build development-only mock verification adapters
using synthetic data. Clearly distinguish extracted references, format validation,
unverified references, unavailable verification and genuinely verified records.
Integrate the reference-check experience into the unified evidence report where
appropriate. Implement Hebrew RTL and English interfaces. Test complete user journeys on
the Android emulator."

**Owner boundaries (2026-12-08):**

1. A valid reference number does not establish that a message is authentic. An invalid or
   missing reference does not by itself prove fraud.
2. No unauthorised API, scraping, authentication bypass, reference enumeration, real
   customer record or external transmission of a reference number.
3. Every earlier privacy, security and release gate stays, including G-008-R. Community
   redaction is never described as guaranteeing anonymity.
4. Only the source verification the implementation needs. An external integration that
   is not available is deferred, not waited for.
5. No paid service, push, merge or production deployment.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See the reference numbers a message quotes (Priority: P1)

A user received an SMS saying a parcel is held at customs, quoting an item number, or a
message saying they owe a traffic fine, quoting a fine number. They paste it into the
app. Next to the other checks, the app lists each reference number it found, says which
organisation such a number belongs to, and says whether the number matches the format
that organisation's documented standard describes. It also says plainly what the app has
**not** done: it has not checked the number with the organisation.

**Why this priority**: knowing which number to check, and with whom, is the first step,
and it needs nothing to leave the device.

**Independent Test**: paste a synthetic message with a postal item number in the UPU S10
format and a synthetic fine number. Confirm both are listed with their organisation, the
postal number's format result, "no documented format" for the fine number, and
"not checked with the organisation" for both.

**Acceptance Scenarios**:

1. **Given** a message quoting a 13-character postal item number with a correct check
   digit, **When** the references are shown, **Then** the number is listed as a postal
   item number for Israel Post, "found in the message", with the format result "matches
   the UPU S10 format, including its check digit".
2. **Given** the same number with one digit changed, **When** shown, **Then** the format
   result is "does not match: the check digit does not fit", with the caveat that a
   typing error can cause this and that it does not by itself prove fraud.
3. **Given** a message about a police traffic fine quoting a number, **When** shown,
   **Then** the number is listed as an Israel Police traffic fine number with the format
   result "no documented format to check against".
4. **Given** a message with no reference number, **When** shown, **Then** the section says
   none was found and that finding none says nothing either way.
5. **Given** any listed number, **Then** its verification status reads "not checked with
   the organisation", and the section states both rules: a valid number does not make a
   message genuine; an invalid or missing one does not by itself prove fraud.

---

### User Story 2 - Check it on the official site, not through the message (Priority: P1)

The user opens a number. The app shows what is known about it, and offers the official
site of the organisation, taken from the app's own list and never from the message. It
shows the message's own link next to the official address, so the user can see they
differ. The user can copy the number, and can open the official site after a
confirmation that says the app sends nothing: they type or paste the number there
themselves.

**Why this priority**: this is the safe action the feature exists to offer. A phishing
message's link is the thing to avoid.

**Independent Test**: open a listed number. Confirm the official address is the listed
one, not the message's link; copy the number; open the official site through the
confirmation; confirm the address opened is exactly the listed one, with nothing
appended.

**Acceptance Scenarios**:

1. **Given** a number from a message whose link is `parcel-il.example`, **When** the
   detail opens, **Then** it shows the official address for Israel Post from the app's
   list, and the message's link host as inert text, labelled as the message's link.
2. **Given** the detail, **When** the user chooses to open the official site, **Then** a
   confirmation names the destination, says the number is not sent, and offers to open
   or cancel.
3. **Given** the confirmation, **When** the user opens the site, **Then** exactly the
   listed address is opened, without the number or any other value added.
4. **Given** the site cannot be opened on the device, **When** the user tries, **Then**
   the app says so and shows the address to type.
5. **Given** the detail, **When** the user copies the number, **Then** only the number is
   copied, and only because the user asked.

---

### User Story 3 - Development verification with synthetic records (Priority: P2)

A developer runs the development build with the mock verification service. For a
synthetic number, they ask to check it with the mock service. The app shows a synthetic
record, labelled as synthetic test data that is not a real verification. A number the
mock does not know gives "no synthetic record"; the mock can also simulate an outage
("verification unavailable"). Without the mock, the same action is absent, and the
detail says verification with the organisation is not available in the app.

**Why this priority**: the architecture for real integrations must be exercised without
any real integration existing.

**Independent Test**: in the development build with the mock, check a synthetic number
(record shown, labelled synthetic), an unknown one (no record), and the outage number
(unavailable). In a build without the mock, confirm no check action and the
"not available" statement.

**Acceptance Scenarios**:

1. **Given** the mock and a synthetic known number, **When** checked, **Then** a record is
   shown with the label "synthetic test record, not a real verification" and its
   provenance.
2. **Given** an unknown number, **When** checked, **Then** "no synthetic record found",
   with the reminder that a missing record does not prove fraud.
3. **Given** the outage number, **When** checked, **Then** "verification unavailable",
   with its reason, never "no record".
4. **Given** no mock, **Then** no check action is offered and the detail states that no
   authorised integration exists.
5. **Given** any check, **Then** it ran only because the user asked, and nothing left the
   device.

---

### User Story 4 - Find references from the home screen (Priority: P2)

From the development section of the home screen, the user opens "Check a reference
number", pastes a message or types a number, and gets the same list and detail as in
the evidence summary.

**Independent Test**: open the entry, paste a synthetic message, and reach the detail.

**Acceptance Scenarios**:

1. **Given** the entry, **When** the user pastes a message and asks to find numbers,
   **Then** the list appears with the same states as in the summary.
2. **Given** a bare number typed alone, **When** it has the S10 shape, **Then** it is
   found without any context word.

---

### User Story 5 - Release builds expose none of this (Priority: P1)

A release build shows no reference section, no entry and no route, whatever flag it is
built with, until G-009-R is recorded.

**Independent Test**: build a release APK with the development flag and confirm none of
the feature's routes, keys or destinations are in it.

---

### Edge Cases

- A number printed with spaces (`RR 123 456 785 IL`) or in lower case is recognised and
  shown in its normal form.
- Two numbers in one message are listed separately; the same number twice is listed once.
- A phone number near the word "fine" is not taken as a fine number.
- A fine-like number in a message that names neither the police nor traffic is not
  listed: municipal parking fines are out of scope, and the section says so.
- A postal-looking number without the S10 shape is listed only when the message names
  Israel Post.
- The message's link uses a look-alike of the official domain: the official address is
  still the listed one, and the two are shown apart.
- The message contains directional control characters: values are shown in isolates and
  cannot reorder the surrounding text.
- A screen reader reads each state as a word; no state is shown by colour alone.
- At 200 % text size every control remains reachable.

## Requirements *(mandatory)*

### Functional Requirements

**Extraction (on the device)**

- **FR-30-01**: The app MUST find candidate reference numbers in a text the user placed in
  the app, on the device, deterministically, with no network and no AI.
- **FR-30-02**: Postal item numbers MUST be found by their UPU S10 shape (two letters,
  nine digits, two letters, optionally spaced) anywhere in the text, and by a
  postal-number context phrase when the text also names Israel Post.
- **FR-30-03**: Traffic fine numbers MUST be found only next to a fine or report phrase,
  and only when the text names the police or traffic. Phone numbers MUST NOT be taken as
  fine numbers.
- **FR-30-04**: Each candidate MUST record its organisation, its kind, its normal form,
  where in the text it was found, the cue that found it, and the extraction method and
  version.

**Format validation (documented formats only)**

- **FR-30-05**: A format check MUST exist only where a published standard or an official
  source documents the format. Each check MUST name its source.
- **FR-30-06**: Postal item numbers MUST be checked against UPU S10: structure and check
  digit. The country code MUST NOT be checked against a country list.
- **FR-30-07**: Where no documented format is known (today: Israel Police fine numbers,
  and Israel Post numbers without the S10 shape), the result MUST be "no documented
  format", and no length, prefix or checksum rule may be invented.
- **FR-30-08**: A format result MUST NEVER be worded as a verdict on the message: a match
  says the number is well formed; a mismatch says it is not, possibly by a typing error.

**States**

- **FR-30-09**: The app MUST keep five things apart, each with its own word and icon:
  (1) found in the message (extracted); (2) the format result; (3) not checked with the
  organisation (unverified, the default); (4) verification unavailable, with its reason;
  (5) a record returned by an authorised integration (genuinely verified record). A
  synthetic record MUST be labelled as such and MUST NEVER be shown as state 5.
- **FR-30-10**: Every surface that shows a reference MUST state: a valid or verified
  number does not make a message genuine; an invalid or missing one does not by itself
  prove fraud.

**Verification architecture**

- **FR-30-11**: Each organisation MUST be described by one registry entry: its names, the
  kinds it covers, its extraction cues, its format check (if documented), its official
  destination, and its verification adapter.
- **FR-30-12**: The application MUST contain no adapter that contacts an organisation.
  Its only adapter reports "no authorised integration". Any real adapter needs its own
  PRD amendment and the five preconditions for that organisation (gate G-009-V).
- **FR-30-13**: A verification MUST run only on the user's explicit action, for one
  number at a time. No automatic check, no batch, no retry loop, no enumeration of
  neighbouring numbers.
- **FR-30-14**: Development mock adapters MUST live outside the application code, use
  only synthetic numbers and records, and label every result synthetic.

**Official destinations and handoff**

- **FR-30-15**: Each official destination MUST come from the app's own list, record how it
  was identified, from which independent sources and on what date, and point at a
  page of the organisation's own domain or the government portal. It MUST NEVER be
  derived from the message.
- **FR-30-16**: Opening a destination MUST follow an explicit confirmation naming it, and
  MUST open exactly the listed address, with no reference number, query or other value
  added. The device side MUST refuse any address not on its own list.
- **FR-30-17**: The detail MUST show the message's link hosts as inert text, apart from
  the official address. Links from the message MUST NEVER be openable.
- **FR-30-18**: Copying a number MUST happen only on the user's explicit action and copy
  only that number.

**Privacy and gating**

- **FR-30-19**: No reference number, message text or result MUST leave the device, be
  stored, or be logged.
- **FR-30-20**: The feature MUST be compiled only into development builds behind a
  development flag that release builds ignore, until the owner records G-009-R.
- **FR-30-21**: In the FR-27 summary, the reference section MUST be a separate,
  development-only section. It MUST NOT change the released sections, add to their
  recommendations, or combine with them into a level, score or verdict.

**Presentation (NFR-14)**

- **FR-30-22**: Links and redaction placeholders in right-to-left text MUST be displayed in
  a readable order by display-only means, without changing the stored or editable text.

### Key Entities

- **Organisation profile**: an organisation's identity, names in both languages, the
  reference kinds it covers, cues, format check, official destination and adapter.
- **Reference candidate**: a number found in the text: organisation, kind, normal form,
  position, cue, method and version.
- **Format result**: matches a documented format, does not match it (with the reason), or
  no documented format; always with the source.
- **Official destination**: an address from the app's own list, its identification
  record (sources, date, method) and its re-verification due date.
- **Verification outcome**: not checked; unavailable (reason); no record; record found.
  A record carries its provenance: synthetic or authorised integration.

## Success Criteria *(mandatory)*

- **SC-01**: Every synthetic postal number with a correct S10 check digit in the test set
  is found and marked as matching; every one with a wrong check digit is marked as not
  matching (100 % of the set).
- **SC-02**: No phone number, amount or date in the test set is listed as a reference.
- **SC-03**: The address opened by the handoff equals the listed address for 100 % of
  attempts, and none contains a number from the message.
- **SC-04**: A synthetic record is never shown with the wording of a genuinely verified
  record (0 occurrences across tests).
- **SC-05**: The full journey (paste, list, detail, copy, official handoff, mock check)
  passes on the Android emulator in Hebrew and in English.
- **SC-06**: A release build contains none of the feature's routes or keys.
- **SC-07**: Every screen passes the tap-target, label and contrast checks, and lays out
  at 200 % text.

## Assumptions

- Israel Post and Israel Police offer no authorised integration known to the project
  today. Searching for one is deferred, not a blocker (owner boundary 4).
- The UPU S10 check-digit algorithm is documented by the UPU standard S10 and reproduced
  publicly; it is used as documented (research R2).
- No public official source available to the project documents the structure of an
  Israel Police traffic fine number, or of Israel Post domestic numbers that are not
  S10. The official pages could not be read by automated fetch (HTTP 403), so this is
  re-checked by hand before G-009-R (research R3).
- The official destinations are identified from independent sources but were not opened
  by the project, because the sites refuse automated access. G-009-R requires the owner
  to open each by hand (research R4).
- Recognition covers Hebrew and English cues. Arabic cues are not covered, and the
  section says so.
- Municipal fines, other couriers and other organisations are out of scope. The registry
  allows adding them later.
