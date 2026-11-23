# PRD Amendment 001 — Inbound shared-text intake

**Status:** proposed, pending owner approval
**Date:** 2026-11-23
**Amends:** `docs/PhishGuard_AI_PRD.pdf` v1.0 (18.11.2026) — §7, §8, §9, §12
**Reason:** Phase 1 of the "Instant SMS protection" product pillar was approved as
**user-initiated message checking**. The PRD v1.0 describes only *outgoing* system
share (FR-16) and says nothing about PhishGuard *receiving* text that the user
chose to share to it from another app. The capability therefore has no FR to trace
to, which Constitution I forbids.

> The PRD is distributed as a PDF and cannot be edited from this repository.
> This file is the normative amendment text; the PDF must be regenerated from it
> before the MVP is submitted. Until then, this file governs for the sections it
> names.

---

## A. New functional requirement

Insert into §8, "ניהול דוחות ויכולות המשך", after FR-22:

| מזהה | פעולה ותוצאה נדרשות | משתמש | עדיפות |
|---|---|---|---|
| **FR-23** | לקבל טקסט שהמשתמש שיתף לאפליקציה מיישום אחר — דרך שיתוף המערכת (`ACTION_SEND`, `text/plain`) או דרך פעולה על טקסט מסומן (`ACTION_PROCESS_TEXT`) — ולהציגו בשדה הקלט לעריכה. אישור השליחה הקיים (FR-04) נדרש לפני כל ניתוח; שיתוף אינו שליחה. אין קריאת הודעות, התראות או לוח העתקה, ואין בקשת הרשאות SMS, התראות או נגישות. | מקומי | Must |

**English (non-normative):** receive text the user deliberately shared into the
app from another app, via the system share sheet (`ACTION_SEND`, `text/plain`) or
the text-selection action (`ACTION_PROCESS_TEXT`), and place it in the editable
input field. The existing upload confirmation (FR-04) is still required before any
analysis — sharing is not sending. No reading of messages, notifications or the
clipboard, and no SMS, notification or accessibility permissions are requested.

### Why this is a `Must` and not a `Should`

It is the entire delivered content of the approved Phase 1, and it is the only
mechanism by which "instant" checking is possible at all without permissions that
Google Play will not grant (see the feasibility report). It adds no new screen, no
new consent gate and no new stored field; it adds one new way to *reach* S02.

---

## B. Clarification to §7 ("מה אינו נכלל בפרויקט")

The existing exclusion stands unchanged:

> לא ייכללו קריאת SMS או WhatsApp ברקע, גישה לתיבות דואר, חסימת הודעות או אתרים…

Append this clarifying sentence:

> קבלת טקסט שהמשתמש שיתף במפורש מיישום אחר אינה קריאת הודעות ברקע: היא יזומה
> בידי המשתמש, חד-פעמית, ואינה מקנה לאפליקציה גישה לתיבת ההודעות. האפליקציה אינה
> מזהה הודעות אוטומטית ואינה מתריעה על הודעות שלא שותפו אליה במפורש.

**English:** receiving text the user explicitly shared from another app is not
background message reading: it is user-initiated, one-shot, and grants the app no
access to the message store. The app does not detect messages automatically and
does not alert on messages that were not explicitly shared to it.

**This amendment does not weaken the exclusion.** Automatic SMS detection,
notification reading and accessibility-based reading remain out of scope (`Won't`).

---

## C. New row in the §12 permissions table

| יכולת | שימוש ומדיניות הרשאה | התנהגות בסירוב או בהיעדר |
|---|---|---|
| **שיתוף נכנס** (`ACTION_SEND` / `PROCESS_TEXT`) | קבלת טקסט שהמשתמש בחר לשתף אל האפליקציה. **אין הרשאה נדרשת כלל** ואין גישה לתיבת ההודעות. הטקסט מוצג לעריכה ואינו נשלח בלי אישור. | אם יישום המקור אינו מציע שיתוף טקסט, נשארת העתקה והדבקה כמסלול המתועד. **נבדק: ב-Google Messages (גרסה 20261106, Android 17) לחיצה ארוכה על הודעה בודדת מציעה העברה, העתקה, סימון בכוכב, מחיקה, בחירת עוד ומידע — ואין פעולת שיתוף.** לכן מסלול ה-SMS הוא העתקה והדבקה, ואין להציג אותו כבדיקה בלחיצה אחת. |

The existing row "מיקום אנשי קשר ו-SMS — אינם נדרשים לאף תרחיש MVP. לא תתבקש גישה
למיקום, לאנשי קשר, לתיבת SMS או לחשבון דוא״ל" is **unchanged and still true**:
this amendment requests no permission of any kind.

---

## D. Extension to US-01 (§9)

US-01 ("בדיקת טקסט בשליטת המשתמש") maps to FR-02, FR-04, FR-06, FR-07, FR-08.
Add FR-23 to that mapping and add these acceptance scenarios:

- בהינתן הודעה ביישום אחר, כאשר אשתף אותה אל PhishGuard, אז הטקסט יוצג בשדה הקלט
  לעריכה ולא תצא בקשת ניתוח עד שאאשר את השליחה.
- בהינתן טקסט שכבר שותף והוצג, כאשר אשתף טקסט אחר, אז הטקסט החדש יחליף אותו,
  אישור קודם לא יחול עליו, ובדיקה שהייתה בתהליך תבוטל בלי להציג דוח.
- בהינתן שיתוף ריק או רווחים בלבד, כאשר הוא יתקבל, אז לא ישתנה הטקסט הקיים ולא
  תצא בקשת ניתוח.

---

## E. What this amendment explicitly does **not** authorise

1. Reading SMS, MMS or RCS messages (`RECEIVE_SMS`, `READ_SMS` — not requested).
2. Notification access (`BIND_NOTIFICATION_LISTENER_SERVICE` — not requested).
3. Accessibility-service text capture (not requested).
4. Background clipboard reading (already forbidden by §12 and Constitution II).
5. Any claim, in UI copy, store listing or documentation, that PhishGuard provides
   *automatic* SMS protection. It does not. See `specs/002-shared-text-intake/spec.md`
   §"Non-goals" for the wording constraint.

---

## F. Consequential documents

| Document | Change |
|---|---|
| `.specify/memory/constitution.md` | v2.0.0 → v2.1.0: Principle II permits inbound share as an initiating action; Principle VIII envelope extended with FR-23. |
| `specs/002-shared-text-intake/spec.md` | New feature spec citing FR-23, FR-02, FR-04, US-01. |
| `specs/002-shared-text-intake/plan.md` | Architecture and the intent-delivery contract. |
| `specs/002-shared-text-intake/tasks.md` | T201–T216. |
