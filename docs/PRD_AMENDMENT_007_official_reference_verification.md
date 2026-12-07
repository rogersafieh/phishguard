# PRD Amendment 007: official reference verification (FR-30)

**Status:** **authorised by the project owner, 2026-12-08, for local development,
on-device checks and synthetic testing only** (owner instruction quoted in §F). Any
integration that contacts an organisation, any transmission of a reference number, and
release of FR-30 are **not authorised**. Release needs gate G-009-R (§D); each
verification integration needs gate G-009-V for its organisation (§E).
**Date:** 2026-12-08
**Amends:** `docs/PhishGuard_AI_PRD.pdf` v1.0. Changes §8 (new FR-30), §10 (new screen
group S08 and a development section on S03b) and §9 (new US-10).
**Strategic numbering:** Strategic Feature 6, engineering milestone 009
(`docs/FUTURE_RESEARCH.md`, FR-1). This amendment turns that research item into a
specified feature within the limits below.

> The PRD is a PDF that cannot be edited here. This file is the normative text and
> governs for the sections it names until T442 consolidates the PRD.

## A. New functional requirement

Insert into §8 after FR-29 (Amendment 006):

| מזהה | פעולה ותוצאה נדרשות | משתמש | עדיפות |
|---|---|---|---|
| **FR-30** | לזהות **במכשיר** מספרי אסמכתה שמופיעים בהודעה חשודה (מספר פריט דואר של דואר ישראל, מספר דוח תנועה של משטרת ישראל), ולהציג לכל מספר: לאיזה ארגון הוא שייך, האם הוא תואם **לתבנית מתועדת** (רק כשיש תיעוד מפורסם; אין להמציא תבנית או ספרת ביקורת), ושהוא **לא נבדק מול הארגון**. האפליקציה מציעה לפתוח את **האתר הרשמי מהרשימה של האפליקציה**, לעולם לא את הקישור שבהודעה, אחרי אישור, ובלי לשלוח את המספר. מספר תקין אינו מוכיח שההודעה אמיתית; מספר שגוי או חסר אינו מוכיח לבדו הונאה. | מקומי | Should |

**English (non-normative).** On the device, find reference numbers quoted in a
suspicious message (an Israel Post item number, an Israel Police traffic fine number).
For each, show which organisation it belongs to, whether it matches a **documented**
format (only where a published source documents one; no invented format or checksum),
and that it has **not been checked with the organisation**. Offer to open the
organisation's **official site from the app's own list**, never the message's link,
after a confirmation, without sending the number. A valid number does not prove a
message genuine; an invalid or missing one does not by itself prove fraud.

## B. Rules for FR-30 (normative)

1. **On the device.** Extraction and format checks are deterministic, use no AI and no
   network, and run on text the user placed in the app.
2. **Documented formats only.** A format check exists only where a published standard or
   official source documents it, and names that source. Where none is known the result is
   "no documented format". At authorisation: UPU S10 (structure and check digit) for
   postal item numbers; no documented format for Israel Police fine numbers or for Israel
   Post numbers that are not S10.
3. **Five states, kept apart.** Found in the message; the format result; not checked with
   the organisation (the default); verification unavailable, with a reason; a record
   returned by an authorised integration. A synthetic record is labelled synthetic and is
   never shown as a verified record.
4. **Both rules on every surface.** A valid or verified number does not make a message
   genuine. An invalid or missing number does not by itself prove fraud.
5. **No contact with any organisation.** The application holds no adapter that contacts
   an organisation. Its only adapter reports "no authorised integration". No API call,
   scraping, authentication bypass or enumeration. A real adapter needs its own amendment
   and gate G-009-V.
6. **Official handoff.** Destinations come from the app's own list, each with a record of
   how it was identified (independent sources, date). Opening one follows a confirmation
   naming it, opens exactly the listed address with nothing appended, and is refused on
   the device for any address not on the list. The message's links stay inert.
7. **User-initiated only.** A check, a copy and a handoff each need the user's explicit
   action, for one number at a time.
8. **Nothing leaves, nothing stays.** No reference number, text or result is sent,
   stored or logged.
9. **Separate from other evidence.** In the FR-27 summary, references form their own
   development-only section. They do not change the released sections or their
   recommendations, and are never combined into a level, score or verdict. FR-26 and
   FR-28 are unaffected.
10. **Synthetic only.** Development mocks live outside the application code and use only
    synthetic numbers and records.

## C. Presentation fix (NFR-14)

Links and redaction placeholders in right-to-left text are displayed in readable order
by display-only means. The stored, editable, selectable or transmitted text never
changes. This applies the existing NFR-14 and needs no new requirement.

## D. Gate G-009-R (release of FR-30's on-device part)

FR-30 stays out of release builds until the owner records G-009-R. It requires:

1. each official destination opened by hand by the owner, confirmed to be the
   organisation's own page, with the date recorded (the project could not open them:
   the sites refuse automated access);
2. a re-check that no official source documents an Israel Police fine number format
   or an Israel Post domestic format, or the addition of that format with its citation;
3. a review of the wording of the five states and of the two rules, in both languages;
4. an accessibility pass on a physical device with TalkBack;
5. the owner's explicit, recorded approval.

## E. Gate G-009-V (a verification integration, per organisation)

No adapter may contact an organisation until, for that organisation, all five
preconditions of the constitution's network-verification clause are met: its own
amendment and specification; security and privacy review (a reference number can be
personal data); a licensing and terms assessment showing an **authorised** interface;
a consent design naming the organisation; and the owner's recorded approval.

## F. Owner instruction that bounds this amendment (2026-12-08)

> "Continue immediately with Feature 009: Official Reference Verification … Prioritize
> Israel Post parcel references and Israel Police traffic fine references. … Implement
> organization-specific format validation only where supported by documented evidence.
> Do not invent reference formats or checksums. … Provide a safe official-website
> handoff using independently verified official destinations, never the URL supplied by
> a suspicious message. Do not automatically send reference numbers to external
> websites. Build development-only mock verification adapters using synthetic data. …
> A valid reference number does not establish message authenticity. An invalid or
> missing reference does not independently prove fraud. No unauthorized APIs,
> scraping, authentication bypass, reference enumeration, real customer records or
> external transmission of reference numbers. Maintain all previous privacy, security
> and release gates, including G-008-R. In particular, community redaction must not be
> represented as guaranteeing anonymity. … No paid services, push, merge or production
> deployment authorized."

## G. Screens and stories

- **S01 Home:** in development builds with the flag, the development section gains
  "Check a reference number (development)".
- **S03b evidence summary:** in development builds with the flag, a "Reference numbers"
  section after the released sections.
- **S08a** find reference numbers (paste or type); **S08b** reference detail: states,
  official destination, the message's link hosts, copy, open the official site, and
  (with the development mock only) a synthetic check.
- **US-10 (new):** as a user who received a message quoting a parcel or fine number, I
  want to know whether the number is well formed and where to check it safely, so that
  I don't use the message's own link.

## H. Not changed

- FR-02, FR-24, FR-27's released sections, FR-29: unchanged in behaviour.
- FR-25 (G9), FR-26 (G-006-5) and FR-28 (G-008-R) stay hidden; their gates are untouched.
- No server endpoint is added. Nothing new is persisted.
