# PRD Amendment 010: check the sender, prepare a report, adjust the display (FR-34, FR-35, FR-36)

**Status:** proposed by Rojeh Safieh, 2026-12-28, for review in the pull requests for
features 016, 017 and 018. Nothing in it is authorised until that review is recorded.
**Date:** 2026-12-28
**Amends:** `docs/PhishGuard_AI_PRD.pdf` v1.0 and Amendment 009. Changes §8 (new FR-34,
FR-35, FR-36), §10 (new screens S11 phone check, S12 report draft, S13 display
settings) and §9 (new US-13, US-14, US-15).
**Reason:** the app checks a message, a link and a screenshot, and (Amendment 009) it
teaches and gives help. Three gaps remain. A user cannot ask about the *number* a
message came from. A user who was scammed has to describe the event from memory to a
bank or the police. And the app has one fixed look, although many of its users are
older people who need larger text. None of the three sends anything off the phone.
Constitution I requires a PRD identifier for each, so this amendment creates them.

> The PRD is a PDF that cannot be edited here. This file is the normative text and
> governs for the sections it names until the PRD is consolidated.

## A. New functional requirements

Insert into §8 after FR-33 (Amendment 009):

| מזהה | פעולה ותוצאה נדרשות | משתמש | עדיפות |
|---|---|---|---|
| **FR-34** | בדיקת מספר טלפון: המשתמש מקליד או מדביק מספר, והאפליקציה קוראת את **מבנה** המספר לפי תכנית המספור הישראלית (סלולרי, קווי, 07X, 1-800 / 1-700 / 1-900, מספר שירות עם כוכבית, מספר קצר, או מספר זר עם קידומת מדינה) ומציגה מה אפשר לדעת ומה אי אפשר. הבדיקה אינה מכריעה אם המספר הונאה או בטוח. המספר אינו נשלח, אינו נשמר ואינו נרשם ביומן. | משתמש מקומי | Should |
| **FR-35** | טיוטת דיווח: טופס מודרך (סוג האירוע, ערוץ הקשר, תאריך, מה קרה, סכום, מספר או כתובת השולח, קישור, תיאור חופשי) שמרכיב טקסט מסודר שהמשתמש יכול להעתיק או לשתף למשטרה, לבנק או למערך הסייבר. מספרים שדומים למספר כרטיס אשראי או לתעודת זהות מוסתרים בטיוטה. הטיוטה נשארת בזיכרון בלבד: לא נשמרת, לא נשלחת על ידי האפליקציה. | משתמש מקומי | Should |
| **FR-36** | תצוגה וגודל טקסט: המשתמש בוחר מצב תצוגה (לפי המכשיר, בהיר, כהה) וגודל טקסט (רגיל, גדול, גדול מאוד). הבחירה חלה מיד על כל האפליקציה ונשמרת בטלפון בלבד. | משתמש מקומי | Should |

**English (non-normative).**

- **FR-34, phone number check:** the user types or pastes a number. The app reads the
  number's **format** against the Israeli numbering plan (mobile, landline, 07X, 1-800 /
  1-700 / 1-900, `*` short service numbers, short numbers, or a foreign number with a
  country code) and says what that shows and what it cannot. It never decides that a
  number is a scam or that it is safe. The number is not sent, stored or logged.
- **FR-35, report draft:** a guided form (incident type, contact channel, date, what
  happened, amount, sender number or address, link, free description) that builds an
  organised text the user can copy or share with the police, a bank or the Cyber
  Directorate. Card-number-like and ID-number-like digit runs are masked in the draft.
  The draft lives in memory only: the app does not store it and does not send it.
- **FR-36, display and text size:** the user picks a display mode (follow the device,
  light, dark) and a text size (standard, large, larger). The choice applies to the
  whole app at once and is kept on the phone only.

## B. Rules (normative)

1. **Nothing leaves the phone.** None of the three features makes a network request.
2. **Format, not verdict (Constitution IV).** FR-34 states facts about a number's
   format and the limits of that. Caller ID can be faked, and the text says so every
   time. No sentence calls a number a scam or safe.
3. **Only named formats.** FR-34 recognises only the formats in FR-34. It never guesses
   an operator, an owner or a location from digits it does not know.
4. **The number is not kept.** FR-34 holds the number in the screen's own state. It is
   not written to preferences, to a log or to the clipboard by the app.
5. **The draft is the user's.** FR-35 shows the whole draft before it is copied or
   shared, uses only what the user typed, and never adds a message the user did not
   enter. Sharing opens the system share sheet through the existing FR-16 channel; the
   app picks no recipient.
6. **Masking is a help, not a guarantee.** FR-35 masks digit runs that look like a card
   or an ID number. It says that other personal details the user typed are still in
   the draft, and does not claim the draft is anonymous.
7. **Only two preferences are stored by FR-36**, as short codes: the display mode and
   the text size. No message, report or other content is written (Constitution VI).
8. **Hebrew first.** All three work in Hebrew (right to left, default) and English
   (FR-29), keep numbers left to right inside right-to-left text (NFR-14), and meet
   NFR-08 and NFR-09, including 200% text size.

## C. New user stories (§9)

- **US-13:** as a user who got a message or call from a number I do not know, I want to
  know what the number's format shows, so I can decide whom to trust.
- **US-14:** as a user who was scammed, I want a ready, organised description of what
  happened, so I can report it to the bank or the police without writing it from
  memory.
- **US-15:** as an older user, I want larger text and a dark mode, so I can read the app
  comfortably.

## D. Scope

FR-34, FR-35 and FR-36 are `Should` features inside the MVP envelope: they MAY be
implemented and shipped once this amendment is approved. They are not MVP release
gates, and their absence does not block an MVP release.
