# PRD Amendment 003 — Threat-intelligence hostname check

**Status:** the project owner approved the **decision** to add FR-25 as a
`Should` on 2026-11-24, and its hostname-only design (D10) and separate entry
point (D9, option B) the same day. **This text** is a draft awaiting the owner's
G1 review (`specs/005-threat-intelligence/tasks.md`). No other approval is
recorded here.
**Date:** 2026-11-24
**Amends:** `docs/PhishGuard_AI_PRD.pdf` v1.0 (18.11.2026):

- §6 (KPIs)
- §8 (new FR-25)
- §10 (S01 home: one additional action; new FR-25 screens)
- §11 (interface table)
- §13 (NFR-15)

**Depends on:** PRD Amendment 002 (FR-24), which this amendment does not change.

> The PRD is distributed as a PDF and can't be edited from this repository.
> This file is the normative amendment text for the sections it names, as with
> Amendments 001 and 002. PDF consolidation remains task T442, still pending.

---

## A. Why this amendment exists

FR-24 tells a user what a link's **structure** shows — for example, that
`bankleumi.co.il.evil.ru` is registered as `evil.ru`. It can't say whether
anyone has **reported** that site. A structurally ordinary phishing domain
produces no FR-24 finding at all.

Public threat-intelligence lists fill part of that gap. FR-25 adds a separate,
separately consented check of a link's **hostname** against such lists. It runs
entirely on the project's own server, against copies downloaded in advance, so
**the hostname is never sent to any list operator or other outside party**.

**Only the hostname is sent.** The rest of the link — where one-time codes,
reset tokens and personal identifiers usually sit — and the message itself stay
on the device. The cost is stated openly: **threats specific to one path on a
shared host can't be identified by this check.** A hostname can itself carry
identifying text, such as a personalised subdomain, so the user sees the exact
hostname before sending.

It's a `Should`, not a `Must`, because its value to Israeli users is unproven.
The only candidate source so far, CERT Polska, is built to protect Polish users.
Whether it, or any later source, detects Israeli campaigns soon enough to matter
is the question Feature 005's evaluation exists to answer.

### Distinguished from FR-22

FR-22 ("Could", fraud-alert feed) **displays news about fraud campaigns**.
FR-25 **matches one user-supplied hostname against indicator lists**. They share
no data, screen or behaviour. This amendment neither implements nor promotes
FR-22.

---

## B. New functional requirement

Insert into §8 after FR-24 (Amendment 002):

| מזהה | פעולה ותוצאה נדרשות | משתמש | עדיפות |
|---|---|---|---|
| **FR-25** | לאפשר, לאחר אישור מפורש נפרד, בדיקה של **שם האתר (hostname)** של קישור מול מאגרי מודיעין איומים שהורדו מראש לשרת הפרויקט, ממקורות שתנאי הרישיון שלהם מתירים את השימוש ושבעל הפרויקט אישר כל אחד מהם בנפרד. **שם האתר מחולץ ומנורמל במכשיר**, כולל כל תתי־הדומיינים, ואינו מקוצר לדומיין הרשום. **רק שם האתר נשלח**: הנתיב, הפרמטרים, החלק שאחרי `#`, פרטי משתמש, מספר פורט, יתר הקישור וההודעה עצמה אינם נשלחים. שם האתר המדויק שיישלח מוצג למשתמש לפני האישור. השרת מאמת את שם האתר מחדש. הבדיקה מתבצעת כולה בשרת הפרויקט, הפועל על תשתית Cloudflare, ספקית התשתית של הפרויקט. בבדיקה זו שם האתר אינו נשלח למפעילי המאגרים או לכל גורם חיצוני אחר מלבד ספקית התשתית, וקוד הפרויקט אינו שומר אותו ואינו רושם אותו ביומנים. כתובת IP אינה נשלחת כלל, ותוצג כתוצאה שלא ניתן לבדוק. כל התאמה תוצג כ"התאמה למאגר מודיעין איומים" ותציין את שם המקור, את הקטגוריה כפי שפרסם המקור, את רמת ההתאמה (שם אתר מדויק, או דומיין ותתי־הדומיינים שלו), את מועד הרישום במקור אם פורסם, ובנפרד את המועד שבו המאגר שלנו קלט את הרשומה לראשונה — **ולא כקביעה שהאתר זדוני**. רשומה של תת־דומיין לא תיוחס לעולם לדומיין האב או לדומיין מקביל. **איומים הייחודיים לנתיב מסוים באתר משותף אינם ניתנים לזיהוי בבדיקה זו**, והדבר ייאמר למשתמש. קלט פגום, שם אתר שלא ניתן לבדוק, היעדר התאמה והתאמה יוצגו כארבע תוצאות נפרדות; **שם אתר שלא ניתן לבדוק לא יוצג לעולם כהיעדר התאמה**, והיעדר התאמה לא יוצג כקביעה שהאתר בטוח. לכל מקור יוצג מצבו: נבדק, לא עדכני, חלקי, ממתין לבדיקה או לא זמין; מצבים אלה עשויים להתקיים יחד, ואז יוצגו כולם. רשומה חדשה הנוגעת לאתר רשמי חשוב תעוכב לבדיקה אנושית; בזמן ההמתנה יוצג שמידע הנוגע לאתר ממתין לבדיקה, **ולא היעדר התאמה**. אתר רשמי אינו מוחרג אוטומטית מהבדיקה. **FR-24 והתנהגותו אינם משתנים.** | מקומי | Should |

**English (non-normative):**

- **What's checked.** After a separate explicit consent, the link's
  **hostname** is checked against threat-intelligence lists downloaded in
  advance to the project server. The sources' licences must permit the use, and
  the owner approves each source individually.
- **On the device.** The hostname is **extracted and normalised on the
  device**, with all subdomains kept; it's never reduced to the registrable
  domain.
- **What's sent.** **Only the hostname.** Never the path, query, fragment,
  userinfo, port, the rest of the link, or the message. The user sees the exact
  hostname before consenting, and the server re-validates it.
- **Where it goes.** The check runs entirely on the project server, which runs
  on Cloudflare, the project's infrastructure provider. In this check the
  hostname is sent to no list operator, and to no other outside party apart
  from that infrastructure provider. The project's code doesn't store or log
  it. No claim is made about processing at the infrastructure level. An IP
  address is never sent; it's shown as a result that can't be checked.
- **How a match is shown.** As a *threat-intelligence match*, naming the source,
  the source's own category, the granularity (exact host, or domain and its
  subdomains), the source's listing time if published, and, separately, the
  time our copy first observed the entry. **It is never presented as a finding
  that the site is malicious.** A subdomain listing is never attributed to its
  parent or to a sibling.
- **What it can't see.** **Path-specific threats on a shared host can't be
  identified by this check,** and the user is told so.
- **Four results.** Malformed input, an unsupported hostname, no match, and a
  match are shown as four distinct results. **Unsupported is never shown as a
  no-match.** No match is never shown as safe.
- **Source states.** Each source's state is shown: checked, stale, incomplete,
  pending review, or unavailable. These can co-occur, and all are then shown.
- **Quarantine.** A new listing affecting an important official site is held
  for human review. While it's held, the user is told information about this
  site is pending review — **never a no-match**. No official site is
  automatically exempted.
- **FR-24 and its behaviour are unchanged.**

### Why "a listing is not a finding of maliciousness"

A third-party list records **that a third party reported something**, at a
granularity and on evidence the third party chose. Lists contain errors, retain
entries after a site is cleaned, and sometimes list a compromised page on a
genuine domain. Calling a listing "verified" or "malicious" would turn someone
else's claim into ours. FR-25 reports the claim and its provenance, and leaves
the conclusion to the user.

### Why hostname-only, and what it does not promise

- **Why.** Sending the hostname alone keeps the parts of a link most likely to
  carry secrets on the device.
- **What it doesn't promise.** It's **not a promise that a hostname contains
  nothing personal**: a subdomain can be personalised, or carry a tracking token
  or an organisation's internal name. That's why the exact value is shown before
  consent.
- **What would need separate approval.** Any future check against exact-URL
  intelligence would transmit more. **It requires its own privacy assessment and
  owner authorisation**, and this amendment doesn't provide either.

---

## C. §11 — interface table

Add one row:

| ממשק מתוכנן | קלט ופלט | כשל והתנהגות |
|---|---|---|
| **POST /v1/intel/check-url** | קלט: `requestId`, **שם אתר אחד בצורתו הקנונית** (אותיות קטנות, תוויות IDNA בצורת A, ללא נקודה בסוף), `clientVersion`. **אין טקסט הודעה ואין קישור מלא.** פלט: `outcome` — `checked` או `unsupported` עם סיבה; לכל מקור — מצבו ותנאיו; פריטי `threat_intelligence_match` עם מקור, קטגוריה, רמת התאמה, מועד רישום במקור (אם פורסם) ומועד קליטה ראשון. **אין `riskLevel` ואין ציון.** | שם אתר פגום או שאינו קנוני, או גוף בקשה החורג מהחוזה → 400 בהודעה קבועה שאינה מחזירה את הערך, ללא צריכת מכסה. שם אתר תקין שלא ניתן לבדוק (כתובת IP, סיומת לא מוכרת, סיומת ציבורית בעצמה) → 200 עם `outcome: unsupported`, **שאינו היעדר התאמה**. מקור שאינו זמין או שחלה בו שגיאה → מצב "לא זמין" לאותו מקור בלבד, ולא כשל של כל התשובה. **אינו דורש מפתח AI, אינו מזמין עלות ספק AI, ואינו משנה את `/v1/check-url`.** |

The normative contract draft is
`specs/005-threat-intelligence/contracts/intel-check-url.openapi.yaml`. The
canonicalisation both client and server must follow is
`specs/005-threat-intelligence/contracts/hostname-vectors.v2.json`.

---

## D. §13 — NFR-15 (usage limits)

Append:

> בדיקת מודיעין איומים (FR-25) נמדדת במכסה נפרדת משל עצמה — עד 30 בקשות ב־10
> דקות לכל אסימון התקנה ועד 180 בקשות בשעה לכל כתובת IP — ואינה צורכת את מכסת
> בקשות הניתוח או את מכסת בדיקת הקישור המבנית (FR-24). היא אינה מייצרת עלות ספק
> AI, אך צורכת מכסות תשתית ולכן היא חסומה. חריגה ממכסה זו נדחית עם זמן המתנה
> ואינה מייצרת ממצאים.

**English:** FR-25 is metered in its own bucket: up to 30 requests per 10
minutes per install token, and 180 per hour per IP. It consumes neither the
analysis allowance nor FR-24's. It has no AI-provider cost but does consume
infrastructure quota, so it's bounded. Exceeding it is rejected with a wait
time and produces no findings.

---

## E. §10 — entry point and screens (owner decision D9, option B)

FR-25 is reached from **S01 (home) through one additional action**, "בדיקה מול
רשימות איומים", which opens FR-25's own screens:

1. **Paste.** The user pastes a link or a message. Links and hostnames are
   extracted on the device. With no link, nothing is sent.
2. **Choose.** With several links, the user chooses **one** hostname.
3. **Consent.** A separate single-use consent shows the **exact hostname** to be
   sent and states that nothing else is sent.
4. **Result.** The outcome, each source's state and conditions, and any matches.

The S01 action:

- is **not rendered at all** until FR-25's production-enablement gate (G9) is
  recorded (Constitution VIII: no inactive buttons);
- shares no screen, state, consent or request with FR-24;
- leaves FR-24's endpoint, request, response, consent text, screens and client
  code unchanged, which FR-24's existing regression suite continues to assert.

This supersedes the entry point originally proposed under D1, on FR-24's
findings screen. That screen holds no copy of the link, so using it would have
required changing FR-24's client code. **A unified link-check experience is a
recorded future goal**, and needs its own decision and amendment.

---

## F. §6 — KPI applicability

As with FR-24, **KPI-2, KPI-3, KPI-4 and KPI-5 exclude FR-25.** They presuppose
an AI risk level, which FR-25 doesn't produce. FR-25's quality is measured by
`specs/005-threat-intelligence/evaluation-plan.md`.

**KPI-6 applies.** FR-25 is a new transmission path, so its consent gate joins
the refusal scenarios.

---

## G. What this amendment explicitly does not authorise

1. **Any source** not individually approved through its own licence entry and
   owner approval. Approving FR-25 approves no source.
2. **Any download, including for evaluation**, before that source's G6
   evaluation authorisation has become effective.
3. **Google Web Risk, Safe Browsing, VirusTotal**, or any provider whose
   licensing is ambiguous or non-commercial. All are deferred or excluded.
4. **Transmitting anything but the hostname** on this path: no path, query,
   fragment, userinfo, port, rest of the link, or message text.
5. **Exact-URL intelligence**, which needs its own privacy assessment and owner
   authorisation.
6. **Sending the hostname, or anything derived from it, to any list operator or
   outside party**, including passive lookups (RDAP, DNS, certificate
   transparency).
7. **Persisting the hostname** anywhere: logs, analytics, caches or database
   records.
8. **Labelling a listing** as verified, confirmed, malicious or safe.
9. **Promoting** a subdomain listing to its parent or a sibling.
10. **Automatically exempting official sites**, or suppressing evidence that a
    legitimate site has been compromised.
11. **Treating provisional brand-registry records as ownership evidence.**
12. **Any change to FR-24.**
13. **Exposing FR-25 in any surface** before G9.

---

## H. Consequential documents

| Document | Change |
|---|---|
| `.specify/memory/constitution.md` | v2.2.0 → v2.3.0 (MINOR), text pending G1 |
| `specs/005-threat-intelligence/spec.md` | Feature spec citing FR-25, FR-01, FR-04, FR-07, FR-12, FR-24 (unchanged), NFR-07, NFR-13, NFR-14, NFR-15 |
| `specs/005-threat-intelligence/plan.md` | Architecture, ingestion integrity, quarantine, the client normaliser |
| `specs/005-threat-intelligence/contracts/` | API contract and shared hostname vectors |
| `specs/005-threat-intelligence/evaluation-plan.md` | Independent evaluation protocol |
| `specs/005-threat-intelligence/licence-register.md` | Per-source licence assessment |
| `specs/005-threat-intelligence/security-review.md` | Security review for G2 |
| `specs/005-threat-intelligence/privacy-review.md` | Privacy review for G3 |
| `specs/005-threat-intelligence/consent-wording.md` | Bilingual consent and result text for G5 |
| `specs/005-threat-intelligence/tasks.md` | T501 onward, gates G1–G9 |
| `docs/FUTURE_RESEARCH.md` | Records the future goals this amendment names; authorises nothing |
