# PRD Amendment 002 — AI-free URL structural check

**Status:** **approved by the project owner, 2026-11-24**, with one correction
applied: the cost language in §B and §D now says FR-24 incurs no *AI-provider*
cost, rather than implying it has no infrastructure or operational cost.
**Date:** 2026-11-24 (approved 2026-11-24)
**Amends:** `docs/PhishGuard_AI_PRD.pdf` v1.0 (18.11.2026) — §6 (KPIs), §7 (scope
table), §8 (FR-01, new FR-24), §9 (US-01), §10 (S01), §11 (interface table),
§13 (NFR-15)
**Reason:** The project now owns a deterministic, offline URL evidence engine
(Feature 3, milestones M1 and M2a, commits `4e09271` and `0784be6`). The PRD
describes this capability in two places — **FR-07** and the **§11 "רכיב פירוק
כתובות"** component — but models it only as an internal component feeding the
AI message analysis. It therefore has no FR covering (a) a user-initiated flow
of its own, (b) an HTTP endpoint of its own, or (c) operation **without an
Anthropic API key**. Constitution I forbids implementing a feature that cannot
be traced to a PRD identifier, so this amendment creates FR-24.

> The PRD is distributed as a PDF and cannot be edited from this repository.
> This file is the normative amendment text; the PDF must be regenerated from it
> before the MVP is submitted. Until then, this file governs for the sections it
> names.

---

## A. What the PRD already says, and what it does not

Three existing clauses already describe the engine's behaviour, and this
amendment does **not** change any of them. They are quoted because they are the
reason this is an extension rather than a new product direction.

| Source | Text | Status |
|---|---|---|
| **FR-07** (§8) | "לזהות כתובות בתוך הקלט, להציג את שם המארח בפורמט לא לחיץ ולסמן מאפייני מבנה חשודים, בלי לפתוח קישור או לפענח הפניות ברשת" | Unchanged |
| **FR-07 note** (§8) | "סימן מבני הוא אינדיקציה בלבד. דמיון בשם דומיין או כתובת מקוצרת אינם מוכיחים התחזות; **ללא מקור מאמת לא תוצג קביעה שהדומיין שייך או אינו שייך לארגון מסוים**" | Unchanged — and directly satisfied by the M2a evidence gates |
| **§11 component** | "רכיב פירוק כתובות — קלט: כתובות שחולצו מהטקסט. פלט: host, מאפייני מבנה ומגבלות הבדיקה. כתובת לא תקינה תסומן; לא מבוצעת גלישה, שאילתת מוניטין או פתיחת קישור מקוצר ב-MVP" | Unchanged |
| **§7 scope row** | "ניתוח הודעה ומבנה כתובת — סימני מניפולציה ופירוק כתובות **בלי לגלוש אליהן ובלי לאמת בעלות על דומיין**" | Unchanged |

What is missing, and what FR-24 adds:

1. §11 lists the API surface as `POST /v1/ocr`, `POST /v1/analyze` and
   `POST /v1/chat`. The URL component is listed as a *component*, not an
   endpoint, so it can only be reached through `/v1/analyze` — which requires
   an Anthropic key.
2. No FR describes a user flow whose **only** output is the URL component's
   output.
3. Nothing in the PRD states what the product does when the AI provider is
   unavailable or unconfigured, other than FR-12's "check not completed".

---

## B. New functional requirement

Insert into §8, "ניהול דוחות ויכולות המשך", after FR-23 (Amendment 001):

| מזהה | פעולה ותוצאה נדרשות | משתמש | עדיפות |
|---|---|---|---|
| **FR-24** | לאפשר בדיקה מבנית של קישור שהמשתמש הדביק, הפועלת גם ללא מפתח ספק AI וללא הסקה של מודל. הבדיקה תציג את הדומיין הרשום בפועל בפורמט לא לחיץ, סימנים מבניים, עובדות ניטרליות, ייחוס בעלות רק ממקור מאמת, ואת מגבלות הבדיקה — **ולא תפיק רמת סיכון ולא תקבע שהקישור בטוח**. אישור שליחה מפורש (FR-04) נדרש לפני כל שליחה, וטקסט ההסכמה יציין שהכתובת נשלחת לשרת הפרויקט ועשויה לכלול נתיב או פרמטרים פרטיים. אין גלישה ליעד, אין שאילתת DNS, אין פענוח הפניות, ואין העברה לשירות סריקה חיצוני. | מקומי | Must |

**English (non-normative):** allow a structural check of a URL the user pasted,
which works without an AI provider key and without model inference. The check
displays the actual registrable domain in non-clickable form, structural
indicators, neutral facts, ownership attribution **only** from a verifying
source, and the limits of the check — and **produces no risk level and no
statement that the link is safe**. Explicit upload confirmation (FR-04) is
required before any transmission, and the consent text states that the address
is sent to the project server and may contain a private path or parameters. No
browsing to the destination, no DNS query, no redirect resolution, and no
forwarding to an external scanning service.

### Why `Must`

The AI-free check is the only analysis the product can perform at all when the
provider key is absent, over budget, or failing. Without FR-24 the MVP has a
single point of failure outside the project's control: every analysis path
depends on a paid third party.

FR-24 incurs **no AI-provider cost** — no tokens, no model call, no charge
against the §13 provider budget — which is the budget risk it mitigates. It is
**not free of all cost**: every request consumes Cloudflare Workers request
quota, CPU time and Durable Object operations for its rate-limit windows.
Those are real infrastructure and operational costs, bounded by the Workers
Free plan's daily limits and billed per request on a paid plan. "AI-free" in
this amendment means exactly "no AI-provider cost", never "no cost".

### Why it produces no risk level — the one substantive design claim here

FR-08 ("להפיק רמת סיכון מתוך ארבע הרמות המוגדרות") is the **AI analysis**
requirement. §11's output rules define `low` as "לא זוהו סימנים משמעותיים
בקלט" — no significant signs were detected *in the input*. An AI-free check
examines the string's structure only: it does not read the message, does not
assess persuasion or impersonation signals, and consults no reputation source.
Emitting `low` from it would assert "no significant signs" on the strength of a
check that never looked for most of them, which is precisely the false
reassurance §6 and Constitution IV prohibit.

Emitting `unknown` for every result would be literally true but useless: it
would make the four-level scale carry no information in this flow while still
dressing the output as a verdict.

**Therefore FR-24's output is the §11 component's declared output — host,
structural features, limitations — and carries no `riskLevel` field at all.**
The UI presents it as a *link check* (בדיקת קישור), never as a *report* (דוח),
and says in words that it is not a safety determination. A later amendment may
introduce a calibrated mapping from evidence to a level; until that mapping
exists and is tested, there is none.

---

## C. Extension to the §11 API surface

Add one row to the planned-interface table:

| ממשק מתוכנן | קלט ופלט | כשל והתנהגות |
|---|---|---|
| **POST /v1/check-url** | קלט: `requestId`, טקסט מאושר שאורכו עד 2,048 תווים, `clientVersion`. פלט: `urls[]` ובכל אחד `host`, `registrableDomain`, `publicSuffix`, `scheme` וממצאים מסווגים, בצד `messageFindings[]` וגרסאות המקורות. **אין `riskLevel`.** | קלט לא תקין → 400 ללא צריכת מכסה. אין כתובת שמישה בטקסט → תשובה תקינה שמציינת זאת במפורש, לא כשל. חריגת מכסה → 429 עם זמן המתנה. **אינו דורש מפתח AI ואינו מחזיר 503 בהיעדרו.** |

**Explicitly unchanged:** the existing `רכיב פירוק כתובות` row. This amendment
exposes that component through an endpoint; it does not alter what the
component does, and the "לא מבוצעת גלישה, שאילתת מוניטין או פתיחת קישור
מקוצר ב-MVP" restriction continues to govern.

---

## D. Extension to NFR-15 (usage limits)

NFR-15 currently reads: "השרת יאכוף עד 10 בקשות ניתוח ב-10 דקות לכל אסימון
התקנה זמני, לצד תקרת שימוש יומית גלובלית שמוגדרת לפי תקציב הפרויקט."

Append:

> בדיקת קישור ללא AI (FR-24) נמדדת במכסה נפרדת משל עצמה — עד 30 בקשות ב-10
> דקות לכל אסימון התקנה ועד 180 בקשות בשעה לכל כתובת IP — **ואינה צורכת את
> מכסת בקשות הניתוח ואינה נרשמת בתקרת העלות היומית של ספק ה-AI**, מכיוון
> שאינה מייצרת עלות ספק AI כלשהי. היא כן צורכת מכסת בקשות, זמן עיבוד ופעולות
> אחסון בתשתית, ולכן המכסה חסומה ואינה בלתי מוגבלת. חריגה ממכסה זו נדחית עם
> זמן המתנה ואינה מייצרת ממצאים.

**English:** the AI-free link check is metered in a **separate** bucket of its
own — up to 30 requests per 10 minutes per install token and 180 per hour per
IP — and **does not consume the analysis quota and is not recorded against the
AI provider's daily cost ceiling**, because it incurs no AI-provider cost. It
**does** consume request quota, CPU time and Durable Object operations in the
hosting infrastructure, which is why the bucket is bounded rather than
unlimited. Exceeding it is rejected with a wait time and produces no findings.

The limits are higher than the analysis limits for one reason only: the
marginal cost of a request is infrastructure (Workers CPU, request quota, DO
operations) rather than metered AI tokens, so the per-request cost is orders of
magnitude lower — **not zero**. They are bounded because an endpoint with no
AI cost is still an abuse surface and still consumes a finite daily request
allowance. NFR-15's closing
sentence — that the install token is an operational protection and never a user
identifier — applies unchanged.

---

## E. Extension to S01 (FR-01, §8; screen description in §10)

FR-01 requires the home screen to offer "כפתור בדיקה חדשה, כניסה להיסטוריה
ולהגדרות ואת מספר הדוחות השמורים במכשיר". Add a **second** check entry point:

> בבית יוצגו שתי פעולות בדיקה נפרדות: בדיקת הודעה (FR-02, ניתוח AI) ובדיקת
> קישור (FR-24, בדיקה מבנית ללא AI). כל פעולה תתאר בבירור מה היא בודקת ומה
> אינה בודקת, כדי שהמשתמש לא יצפה מבדיקת הקישור להערכת תוכן ההודעה.

**English:** the home screen offers two distinct check actions — message check
(FR-02, AI analysis) and link check (FR-24, AI-free structural check) — each
labelled with what it does and does not examine, so the user does not expect
content assessment from the link check.

This does not introduce a new screen. S01–S04 and S06 remain the MVP screen
set; FR-24's flow is a second path out of S01 into a paste-and-confirm screen
and a findings screen.

---

## F. Extension to US-01 (§9) and new acceptance scenarios

US-01 ("בדיקת טקסט בשליטת המשתמש") maps to FR-02, FR-04, FR-06, FR-07, FR-08,
FR-23. Add FR-24, and add these scenarios:

- בהינתן קישור חשוד, כאשר אדביק אותו במסך בדיקת הקישור ואאשר שליחה, אז יוצגו
  הדומיין הרשום בפועל, הממצאים המבניים ומגבלות הבדיקה — גם כאשר לשרת אין מפתח
  AI.
- בהינתן קישור שהודבק, כאשר לא אאשר את השליחה, אז דבר לא יישלח מהמכשיר.
- בהינתן טקסט שאין בו כתובת שמישה, כאשר אאשר שליחה, אז תוצג הודעה מפורשת שלא
  נמצאה כתובת לבדיקה, ולא יוצג ממצא כלשהו כאילו נבדקה כתובת.
- בהינתן קישור שלא זוהו בו סימנים מבניים, כאשר יוצגו הממצאים, אז **לא** יוצג
  שהקישור בטוח, ותוצג במפורש רשימת מה שלא נבדק.
- בהינתן קישור הדומה לשם של ארגון מוכר שאין לו מקור מאמת במאגר, כאשר יוצגו
  הממצאים, אז לא תוצג קביעה שהדומיין שייך או אינו שייך לאותו ארגון (FR-07).
- בהינתן קישור מקוצר, כאשר יוצגו הממצאים, אז יצוין שהיעד אינו נראה וכי המערכת
  אינה פותחת אותו.

---

## G. Consequence for the §6 KPIs

**KPI-2, KPI-3, KPI-4 and KPI-5 are defined over the AI message analysis and
are measured on it alone.** FR-24 is excluded from all four, for a reason that
must be recorded rather than assumed:

- **KPI-2 / KPI-3** (phishing flagged medium-or-high; legitimate not flagged)
  presuppose a risk level. FR-24 emits none, so it can neither pass nor fail
  them.
- **KPI-4** (≥90/100 samples produce a determinate level) likewise.
- **KPI-5** (p95 ≤ 15 s) is an AI-latency budget. FR-24's own budget is the
  Workers Free CPU limit, already measured at 2.06 ms worst case.

Including FR-24 in those KPIs would let a cheap deterministic check inflate
figures that exist to measure the AI's quality. FR-24's acceptance criteria
live in `specs/004-link-check-flow/spec.md` instead.

**KPI-6 (zero sends without consent; irreversible deletion) DOES apply** and
gains new scenarios: the FR-24 flow is a new transmission path, so its consent
gate is in scope for the ten refusal scenarios.

---

## H. What this amendment explicitly does **not** authorise

1. **Any network access to the URL being checked** — no fetch, no HEAD, no DNS,
   no redirect following, no certificate retrieval. (§11's existing restriction,
   restated because an endpoint named "check-url" invites the assumption.)
2. **Any third-party submission** — no VirusTotal, Google Safe Browsing, PhishTank,
   urlscan.io or equivalent. The URL reaches the project's own Worker and stops
   there.
3. **A risk level, score, percentage, or any wording that a link is safe,
   clean, verified or trusted.** See §B.
4. **Brand-ownership attribution from an unreviewed registry record.** The M2a
   gates stand: 0 domains are currently approved, so the flow currently emits no
   attribution at all, and a provisional record must say what it cannot support.
5. **A clickable link anywhere in the flow.** NFR-13 applies unchanged to the
   new screens.
6. **Persisting the submitted URL** — not in logs, not in storage, not in the
   findings screen's saved state. No history entry is created by FR-24 in this
   amendment; `ScanRecord` (§11) is untouched.
7. **Claiming the check is a substitute for the AI analysis.** The UI must say
   what it does not examine.

---

## I. Consequential documents

| Document | Change |
|---|---|
| `.specify/memory/constitution.md` | v2.1.0 → v2.2.0: Principle IV gains the "no level is also an answer" clause; Principle VIII envelope extended with FR-24; the API-surface and rate-limit constraints extended. |
| `specs/004-link-check-flow/spec.md` | New feature spec citing FR-24, FR-04, FR-07, FR-01, NFR-13, NFR-15, US-01. |
| `specs/004-link-check-flow/plan.md` | Architecture, the endpoint contract, and the evidence-presentation model. |
| `specs/004-link-check-flow/tasks.md` | T401–T43x. |
| `specs/003-url-verification/spec.md` | Note that the engine is now reachable through `/v1/check-url`; the M2a gates are unchanged. |
