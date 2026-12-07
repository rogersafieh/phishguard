# PRD Amendment 006: community scam reports (FR-28) and interface language (FR-29)

**Status:** **authorised by the project owner, 2026-12-07, for local development and
synthetic testing only** (owner instruction quoted in §E). Collecting real community
data, submitting reports to any outside party, hosted storage and production
deployment are **not authorised**. Each needs its own explicit owner approval after a
privacy review and a security review (gate G-008-R, §D).
**Date:** 2026-12-07
**Amends:** `docs/PhishGuard_AI_PRD.pdf` v1.0. Changes §8 (new FR-28 and FR-29), §10
(new screen group S07 and a language setting on S01) and §9 (new US-09).
**Reason:** two owner requests of 2026-12-07.

1. **Community scam intelligence.** PhishGuard checks one message for one user. Nothing
   lets a user tell others what they received, and nothing lets the project learn which
   campaigns are reaching Israeli users. The owner asked for the foundation of an
   independent, privacy-preserving Israeli community scam intelligence system, built
   and tested locally on synthetic data before any real collection is considered.
2. **Interface language.** The interface languages are Hebrew (primary) and English
   (secondary) (Constitution V), but the app fixes Hebrew and offers no way to choose.

Constitution I requires a PRD identifier for both, so this amendment creates FR-28 and
FR-29.

> The PRD is a PDF that cannot be edited here. This file is the normative text and
> governs for the sections it names until T442 consolidates the PRD.

## A. New functional requirements

Insert into §8 after FR-27 (Amendment 005):

| מזהה | פעולה ותוצאה נדרשות | משתמש | עדיפות |
|---|---|---|---|
| **FR-28** | לאפשר למשתמש, **מרצונו ובפעולה מפורשת**, לדווח על הודעת הונאה שקיבל. לפני כל תצוגה לאישור, האפליקציה מסירה **במכשיר** פרטים אישיים מזהים (מספר זהות, כרטיס אשראי, חשבון בנק ו-IBAN, קוד חד-פעמי, שם בפנייה אישית, מספר רכב, טלפון, דוא"ל, וחלקיו האישיים של קישור). המשתמש רואה בדיוק מה ייכלל בדיווח, יכול לערוך אותו, ומאשר **דיווח אחד באישור אחד** שאינו מסומן מראש. הדיווח נשמר כרשומה מובנית עם מקור לכל פריט (provenance). דיווח קהילתי הוא **לא מאומת** כברירת מחדל; "ראיה שנבדקה" דורשת החלטה מתועדת של בודק, ו"מודיעין מאומת" דורש גם מקור רשמי מצוטט ובודק שני. מספר הדיווחים לעולם אינו מעלה דרגה. בשלב זה הדיווח נשמר **רק בתור פיתוח מקומי בזיכרון**, בגרסאות פיתוח בלבד; שום דבר אינו נשלח או נשמר. | מקומי | Should |
| **FR-29** | לאפשר למשתמש לבחור את שפת הממשק, עברית (ברירת מחדל) או אנגלית. כיוון הממשק תואם לשפה (מימין לשמאל או משמאל לימין). הבחירה נשמרת במכשיר בין הפעלות; נשמר רק קוד השפה. טקסט של הודעה שומר על הכיוון שלו. | מקומי | Should |

**English (non-normative).**

- **FR-28:** a user may, voluntarily and by an explicit action, report a scam message
  they received. Before anything is shown for consent, the app removes identifying
  personal details on the device: ID numbers, payment cards, bank accounts and IBANs,
  one-time codes, names in a personal greeting, vehicle plates, phone numbers, e-mail
  addresses and the personal parts of links. The user sees exactly what the report will
  contain, can edit it, and confirms **one report with one consent** that is never
  pre-ticked. The report is a structured record that states the origin of every item.
  A community report is **unverified** by default. "Reviewed evidence" needs a recorded
  reviewer decision; "verified intelligence" also needs a cited authoritative source and
  a second reviewer. The number of reports never raises a tier. In this phase the report
  goes only to an **in-memory local development queue**, in development builds only.
  Nothing is sent or stored.
- **FR-29:** the user chooses the interface language: Hebrew (default) or English. The
  layout follows the language's direction. The choice survives restarts, and only the
  language code is stored, on the device. A message keeps its own direction.

## B. Rules for FR-28 (normative)

1. **Voluntary and explicit.** A report starts only when the user chooses to report a
   text they placed in the app. The app never reads a message store, never collects in
   the background, never reports automatically, and never turns a check into a report
   without the user choosing to. Declining has no effect on any check.
2. **Personal details are removed on the device first.** A deterministic on-device
   detector runs before the preview. It uses no AI and no network. It removes:
   - **always:** Israeli ID numbers, payment card numbers, IBANs and bank account
     numbers, one-time and verification codes, names in a personal greeting, vehicle
     plates in context, and a link's query, fragment and user information;
   - **by default (the user may keep them):** phone numbers, e-mail addresses and a
     link's path, because they may belong to the sender rather than the user.
   Detection is imperfect, and the preview says so.
3. **Review and edit before consent.** The preview shows the exact report: the edited
   text, the structured fields and what was removed (by category and count). The user
   can edit the text, and can keep an item only from the "by default" categories, after
   stating it belongs to the sender. The final text is scanned again. A report with an
   unresolved sensitive item cannot be submitted.
4. **One consent per report.** The confirmation names the destination, is never
   pre-ticked or remembered, and covers only the report on screen. Cancelling returns
   to the editable preview with nothing submitted.
5. **Destination in this phase: a local development queue.** The flow exists only in
   development builds and only when the development flag is set; a release build cannot
   enable it. The queue lives in the app's memory and is cleared when the app process
   ends. No code path transmits a report, and nothing is written to storage.
6. **A structured record with provenance.**
   - **It contains:** the approved text; the channel; who the message claimed to be from
     (sanitised); a coarse received time (today, this week, earlier); indicators
     extracted on the device from the approved text; a summary of removals (category and
     count, never values); and versions.
   - **It never contains:** the original text, a removed value, the install token, a
     device identifier, location, contacts or an exact time.
   - **Every item states its origin:** user statement, user-approved text, on-device
     extraction, reviewer, or published source; and the method and version that
     produced it.
7. **Three tiers, kept apart.**
   - **Unverified community report:** every submission, always.
   - **Reviewed evidence:** a human reviewer recorded a decision with reasons, and the
     residual personal-details check is clean.
   - **Verified intelligence:** reviewed evidence, plus a cited authoritative published
     source (publisher, title, date, retrieval date), confirmed by a **second, different
     reviewer**.

   The number of reports, reporters or duplicates **never** raises a tier. Every
   display names the tier by word and icon, never by colour alone. Rejection and
   retraction are recorded decisions with a reason. "Verified" describes the report's
   correspondence to the cited source, not a guarantee about any other message.
8. **Duplicates, abuse and campaigns.**
   - Exact and near duplicates are detected on the sanitised, normalised text.
   - Repeated submissions by the same pseudonymous reporter count once.
   - Campaigns are grouped by shared indicators and text similarity. A campaign's size
     counts distinct reporters, per tier, and is never turned into a score.
   - Submissions are rate-limited per reporter, and a report needs some content left
     after sanitisation.
   - A report naming a high-impact domain is held for human review. No domain is
     exempted from reports because it is official.
9. **Not evidence anywhere else.** Community reports of any tier are not shown in the
   FR-02, FR-24 or FR-27 results. They are not used in FR-26 rules (Constitution,
   FR-26 clause 7), and are not combined into any score, level or verdict. Showing them
   to users needs its own amendment.
10. **Synthetic data only.** Development, tests and the moderation tool use synthetic
    reports only. Each is labelled synthetic and uses reserved domains (`.example`,
    `.test`, `.invalid`) and fabricated numbers. No real report, message or community
    data is collected, imported or used for evaluation.
11. **The reporter stays in control.** In the same session, the user can withdraw a
    report they submitted to the development queue.

## C. Rules for FR-29 (normative)

1. Hebrew is the default, and the first start is in Hebrew.
2. The control is reachable from S01, is labelled in both languages, and is a single
   choice with the current language exposed to screen readers.
3. The whole layout follows the chosen language: right to left for Hebrew, left to right
   for English. Hostnames stay bidi-isolated (NFR-14). Message text keeps its own
   direction, decided by its first strong character.
4. Only the language code is stored, in the app's private preferences. Nothing about a
   message or a report is stored with it.

## D. Gate G-008-R (release of FR-28)

FR-28 stays out of release builds until the project owner records G-008-R. G-008-R
requires all of:

1. a privacy review: a data-protection impact assessment under Israeli privacy law
   (Privacy Protection Law, 5741-1981, as amended). It covers what leaves the device,
   retention, the reporter pseudonym, withdrawal, and residual-detection error rates
   measured on a labelled synthetic set;
2. a security review of the submission endpoint, hosted storage, moderation access and
   abuse controls;
3. a legal review of publishing or sharing reports that name organisations or domains;
4. a moderation plan: reviewers, the two-reviewer rule and response times;
5. a hosting and cost decision (no paid service is authorised today);
6. the owner's explicit, recorded approval for each of: real collection, external
   submission, hosted storage and production deployment.

## E. Owner instruction that bounds this amendment (2026-12-07)

> "The objective is to build the foundation of an independent, privacy-preserving
> Israeli community scam intelligence system. … Never automatically upload user
> messages, collect background SMS, expose personal information or treat community
> reports as verified evidence. Real community data collection, external submissions,
> hosted storage and production deployment require separate explicit approval following
> privacy and security review. Keep all existing Feature 005 and 006 release gates
> intact. … No paid services, push, merge or production deployment authorized."

## F. Screens and stories

- **S01 Home:** gains the language control (FR-29). In development builds with the
  development flag only, it also shows "Report a scam" (FR-28), marked as a development
  build.
- **S07 "Report a scam"** (new, development builds only): S07a write the report; S07b
  review what will be sent; S07c confirm; S07d submitted, with its tier and a
  withdrawal option.
- **Development moderation tool** (not a product screen): a queue of this session's
  reports and synthetic reports, with duplicates, campaign groups, abuse flags and tier
  decisions.
- **US-09 (new):** as a user who received a scam message, I want to report it without
  exposing my personal details, so that others can be warned once reports are reviewed.

## G. Not changed

- FR-02, FR-04, FR-24 and FR-27 keep their behaviour.
- FR-25 (G9) and FR-26 (G-006-5) stay hidden, and their gates are untouched.
- No server endpoint is added.
- The only new persisted value is the FR-29 language code.
- No community report is persisted.
