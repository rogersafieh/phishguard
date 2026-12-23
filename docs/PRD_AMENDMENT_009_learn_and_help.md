# PRD Amendment 009: learn and get help (FR-31, FR-32, FR-33)

**Status:** proposed by Fares Elias, 2026-12-23, for review by the project owner in the
pull requests for features 013, 014 and 015. Nothing in it is authorised until that
review is recorded.
**Date:** 2026-12-23
**Amends:** `docs/PhishGuard_AI_PRD.pdf` v1.0. Changes §8 (new FR-31, FR-32, FR-33),
§10 (new screens S08 quiz, S09 help, S10 scam-types guide, each reached from S01) and
§9 (new US-10, US-11, US-12).
**Reason:** the PRD's product vision (§2) says the full product helps users "learn to
recognise manipulation patterns and get guidance after possible exposure". Today the
app only checks a message. These three features cover the learning and the help:
practice before a scam arrives, help after one, and a plain description of the common
scam types. None of them sends anything off the phone. Constitution I requires a PRD
identifier for each, so this amendment creates them.

> The PRD is a PDF that cannot be edited here. This file is the normative text and
> governs for the sections it names until the PRD is consolidated.

## A. New functional requirements

Insert into §8 after FR-30 (Amendment 007):

| מזהה | פעולה ותוצאה נדרשות | משתמש | עדיפות |
|---|---|---|---|
| **FR-31** | חידון הונאות: סדרה של הודעות לדוגמה (מומצאות, בלי קישורים לחיצים). לכל הודעה המשתמש עונה "הונאה" או "לגיטימית", ומקבל מיד משוב: האם צדק, הסבר קצר והסימנים שהיה אפשר לזהות. בסוף מוצג ציון. החידון פועל בלי רשת, ושום תשובה או ציון לא נשמרים. | מקומי | Should |
| **FR-32** | מסך עזרה ואנשי קשר לחירום: צעדים מעשיים למי שנפגע מהונאה, ומספרים רשמיים (משטרה 100, מערך הסייבר הלאומי 119) שלחיצה עליהם פותחת את החייגן עם המספר, בלי להתקשר אוטומטית. המשתמש יכול לשמור איש קשר אחד שהוא סומך עליו (שם וטלפון), בטלפון בלבד, ולמחוק אותו. | מקומי | Should |
| **FR-33** | מדריך סוגי הונאות: רשימה של סוגי ההונאות הנפוצים בישראל (חבילה שמחכה לתשלום, דוח תנועה, חשבון בנק שנחסם, "היי אמא, זה המספר החדש שלי", זכייה בפרס, השקעה מובטחת). לכל סוג: איך הוא נראה, דוגמה מומצאת, סימני האזהרה ומה לעשות. פועל בלי רשת. | מקומי | Should |

**English (non-normative).**

- **FR-31, scam quiz:** a series of invented example messages with no tappable links.
  For each one the user answers "scam" or "legitimate" and at once sees whether they
  were right, a short explanation and the signs they could have spotted. A score is
  shown at the end. It works offline, and no answer or score is stored.
- **FR-32, help and emergency contacts:** practical steps for someone who was scammed,
  and official numbers (Israel Police 100, Israel National Cyber Directorate 119).
  Tapping a number opens the phone's dialler with it; the app never places a call. The
  user may save one trusted person (name and phone), on the phone only, and delete it.
- **FR-33, scam types guide:** the common scam types in Israel, each with how it looks,
  an invented example, the warning signs and what to do. It works offline.

## B. Rules (normative)

1. **Nothing leaves the phone.** None of the three features makes a network request.
2. **Invented content only.** Every example message is invented. Addresses in examples
   use invented hosts, are shown as plain text with bidi isolation (NFR-13, NFR-14),
   and are never links.
3. **No false certainty (Constitution IV).** Quiz feedback and the guide describe
   signs to look for. They never state that a message without those signs is safe.
4. **The dialler, not a call.** FR-32 opens the system dialler (`ACTION_DIAL`) with the
   number filled in. It requests no phone permission and never places a call. The
   official numbers come from the app's own list.
5. **One stored contact, on the phone.** FR-32 stores only the trusted person's name
   and phone number, in the app's private preferences, and nothing about any message
   or report. The user can delete it at any time. It is not backed up by the app.
6. **Hebrew first.** All three work in Hebrew (right to left, default) and English
   (FR-29) and meet NFR-08 and NFR-09.

## C. New user stories (§9)

- **US-10:** as a user, I want to practise spotting scams on example messages, so I
  recognise one when it arrives.
- **US-11:** as a user who may have been scammed, I want clear steps and the right
  numbers in one place, so I can act quickly.
- **US-12:** as a user, I want to read how the common scams in Israel look, so I know
  what to watch for.

## D. Scope

FR-31, FR-32 and FR-33 are `Should` features inside the MVP envelope: they MAY be
implemented and shipped once this amendment is approved. They are not MVP release
gates, and their absence does not block an MVP release.
