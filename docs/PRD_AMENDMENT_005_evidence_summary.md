# PRD Amendment 005: evidence-based summary of checks (FR-27)

**Status:** **authorised by the project owner, 2026-12-07**, within the scope of the
owner's five decisions in §C.
**Date:** 2026-12-07
**Amends:** `docs/PhishGuard_AI_PRD.pdf` v1.0. Changes §8 (new FR-27), §10 (new screen
S03b) and §9 (US-01 continuation).
**Reason:** PhishGuard runs separate checks on one suspicious text: the AI message
analysis (FR-02, FR-08, FR-09) and the AI-free link structure check (FR-24). Each
shows its result on its own screen, and nothing lets the user see in one place what
was checked, what was found and what was not checked. Constitution I requires a PRD
identifier for that view, so this amendment creates FR-27.

> The PRD is a PDF that cannot be edited here. This file is the normative text and
> governs for the sections it names until T442 consolidates the PRD.

## A. New functional requirement

Insert into §8 after FR-26 (Amendment 004):

| מזהה | פעולה ותוצאה נדרשות | משתמש | עדיפות |
|---|---|---|---|
| **FR-27** | להציג למשתמש, עבור טקסט שנבדק, סיכום אחד של כל הבדיקות הזמינות: כל בדיקה בחלק נפרד, עם מצבה (בוצעה, בביצוע, לא בוצעה, לא זמינה ומדוע, לא רלוונטית), הראיות שמצאה מסווגות (תצפית מאומתת, הערכת AI, סימן חשוד, מגבלה), מקור הראיה (איזו בדיקה, היכן רצה, גרסה ומועד) ומגבלותיה. **אין ציון, רמה או פסיקה משולבים**: רמת הסיכון מופיעה רק בחלק של ניתוח ה-AI ומיוחסת לו. המסך מציע להריץ בדיקות זמינות שלא בוצעו, כל אחת **באישור שליחה נפרד** (FR-04). ההמלצות מעשיות, וכל אחת נשענת על ראיה מסוימת שמוצגת. בדיקה שלא אושרה לשחרור אינה מוצגת כלל. הסיכום אינו נשמר. | מקומי | Should |

**English (non-normative):** for a checked text, show one summary of every available
check. Each check gets its own section with:

- its status: done, running, not performed, unavailable (with the reason), or not
  applicable;
- its evidence, classified as verified observation, AI assessment, suspicious
  indicator or limitation;
- its provenance: which check, where it ran, its version and when;
- its limitations.

There is **no combined score, level or verdict**. The risk level appears only in the AI
analysis section, attributed to it. The screen offers to run available checks that were
not performed, each after **its own consent**. Recommendations are practical, and each
rests on specific evidence shown on the screen. Checks not approved for release are
not shown in any form. Nothing is saved.

## B. Rules (normative)

1. **No combined verdict.** No score, level, count-based rating, colour or wording may
   combine sources into one judgement. Deterministic evidence never raises, lowers or
   restates the AI level (Constitution IV).
2. **Each item keeps its provenance and limitations.** That means the check that
   produced it, where it ran (on the device or on the project server, and through which
   provider), the engine or model version, the policy version and the time.
3. **Not performed and unavailable are not results.** A check that did not run is shown
   as not performed (and offered) or unavailable (with the reason: no connection,
   service not configured, service failure, limit reached). It is never shown as a clean
   result. Nothing found is not the same as nothing present.
4. **Consent per transmission.** One action may not consent to two transmissions.
   Before a check sends anything, the user sees exactly what will be sent and to which
   service (FR-04, Constitution II). For the link check started from the summary, only
   the web addresses found in the text are sent, never the whole message.
5. **Released checks only.** FR-25 and FR-26 stay hidden until their gates (G9 and
   G-006-5) are recorded. Until then the summary does not name them and shows them
   neither as inactive items nor as "coming soon" (Constitution VIII).
6. **Recommendations are evidence-based.** Each recommendation names the evidence it
   rests on. An independent-verification step is always present (PRD §2). No
   recommendation says or implies that the content is safe.
7. **Synthetic evidence is labelled.** Evidence from synthetic test data may appear only
   in development tools, and always under a visible "synthetic, not real" label. It never
   appears in the app build.
8. **Not a report.** The summary can hold evidence from checks that make no assessment,
   so it is not titled a report (`דוח`) (Constitution IV). Its title is "מה מצאו
   הבדיקות" ("What the checks found").
9. **No persistence.** The summary lives in memory while the flow is open and is cleared
   when the user leaves it (Constitution VI). Saved reports and history stay out of scope.

## C. Owner decisions that bound this amendment (2026-12-07)

1. Amendment 005 (FR-27) is authorised within this scope.
2. Evidence sources are not combined into an overall risk score or verdict.
3. The summary offers to perform missing available checks, with separate consent
   wherever required.
4. Saved reports and persistent history remain out of scope.
5. Recommendations are practical and evidence-based.

## D. Screens and stories

- **S03b "What the checks found"** (new): reached from the S03 report and from the
  FR-24 findings screen ("See all the evidence"). It has a status line for each check,
  one section per check, evidence-based recommendations, an "I already responded" help
  action, and a way back home.
- **US-01, continued:** after one check, the user can see in one place what each check
  found, run the missing one with its own consent, and get practical next steps.

## E. Not changed

FR-02, FR-04, FR-08, FR-09, FR-24 and their screens keep their behaviour. FR-25 and
FR-26 stay hidden. No data entity is added (§11), and nothing new is stored.
