# INCD inquiry — DRAFT, NOT SENT

**Status:** draft. **Not sent.** The owner's instruction of 2026-11-24 is to
keep it unsent. Sending requires the owner's decision, and B1 resolved first.
**Purpose:** ask whether verified, machine-readable phishing indicators are
available to independent Israeli cybersecurity products, and on what technical,
commercial and licensing terms.

---

## B1 — channel not yet verified

gov.il returns HTTP 403 to automated reading, so no channel's stated purpose was
read directly. The addresses below appeared in search results only:

| Address | Purpose as surfaced by search | Suitable? |
|---|---|---|
| 119@cyber.gov.il / phone 119 | Reporting cyber incidents | ❌ incidents only |
| tora@cyber.gov.il | Public comment on removing sensitive information; stated not to be for contracting | ❌ |
| TITAN@cyber.gov.il | A call to join a professional information-sharing group; deadline 31.07.2024 | ⚠️ possibly closed, but shows that such groups exist |
| team@cyber.gov.il | Appeared on an INCD page; purpose not seen | ⚠️ **likeliest route — to be verified** |

**Before sending:** open INCD's contact page in a browser and confirm the right
channel for a non-incident, private-sector inquiry.

**Programme to ask about:** **סייבר־נט**, INCD's vetted sharing network.
Secondary reporting describes free membership after CISO verification and a
signed usage agreement, and the sharing of attack indicators. Whether a consumer
product may act on its indicators for end users is the open question.

---

## Draft text

**נושא:** פנייה מקצועית — אפשרות לקבלת אינדיקטורים מאומתים של פישינג בפורמט ממוחשב עבור מוצר הגנה ישראלי עצמאי

שלום רב,

שמי [שם מלא], [תפקיד] ב־[שם המיזם / הארגון]. אנו מפתחים את PhishGuard, אפליקציית אנדרואיד בעברית (עם תמיכה באנגלית) שנועדה לסייע לאזרחים בישראל לבדוק הודעות וקישורים חשודים לפני שהם לוחצים עליהם. האפליקציה נמצאת בשלבי פיתוח, ובכוונתנו להפעילה בעתיד גם כמוצר מסחרי.

במסלול הבדיקה מול מאגרי איומים, המוצר בנוי על עקרון פרטיות מחמיר: מהמכשיר נשלח לשרתי הפרויקט שם האתר בלבד — ללא הנתיב, הפרמטרים או תוכן ההודעה — ושם האתר אינו נשלח למפעילי המאגרים או לגורם חיצוני אחר מלבד ספקית התשתית שעליה פועל השרת. הבדיקה מתבצעת בשרתי הפרויקט בלבד, מול עותקים שהורדו מראש. כל ממצא מוצג יחד עם מקורו ומועד עדכונו. לפי מדיניותנו, היעדר התאמה במאגר לעולם אינו מוצג כקביעה שקישור בטוח, והתאמה למאגר מוצגת כמידע שמקורו בגורם המפרסם — ולא כקביעה חלוטה.

לאור האופי הישראלי של מתקפות הפישינג — התחזות לבנקים, לחברות שילוח ולשירותים ממשלתיים, בעברית ובערבית — נבקש לברר האם המערך מנגיש לגורמים חיצוניים אינדיקטורים מאומתים של פישינג בפורמט ממוחשב, ואם כן, באילו תנאים. נשמח להתייחסותכם לשאלות הבאות:

1. **זמינות:** האם קיים מאגר או פיד ממוחשב של אינדיקטורים מאומתים לפישינג (למשל דומיינים או כתובות URL) שהמערך מנגיש לגורמים מחוץ לממשלה?
2. **זכאות:** האם מוצר הגנה ישראלי עצמאי, שאינו ארגון מפוקח או גוף תשתית, יכול לקבל גישה כזו — למשל במסגרת סייבר־נט או במסגרת אחרת? מהו הליך האימות או ההצטרפות?
3. **תנאים טכניים:** באיזה פורמט ובאיזה ערוץ מועבר המידע (למשל STIX/TAXII, MISP או קובץ CSV), באיזו תדירות הוא מתעדכן, ומהי רמת ההפצה המותרת שלו (TLP)?
4. **תנאי שימוש ורישוי:** האם מותר להשתמש במידע במוצר שעשוי להיות מסחרי, ולהציג למשתמשי הקצה שקישור מופיע ברשימות המערך? האם נדרש ייחוס, והאם קיימות מגבלות על שמירה זמנית, על הפצה מחדש או על אופן הצגת המידע?
5. **עלויות:** האם הגישה כרוכה בתשלום או בהתחייבות כלשהי?
6. **הדדיות:** האם נדרש או מתאפשר שיתוף מידע בחזרה למערך? נבקש להבהיר שלא נעביר קישורים או מידע אישי של משתמשים ללא הסכמתם המפורשת ובהתאם לדין.
7. **דיוק וטיפול בטעויות:** מהו הנוהל לדיווח על התאמה שגויה ולהסרת אינדיקטור, ומהו משך התוקף של אינדיקטור לאחר פרסומו?
8. **גורם מטפל:** אם פנייה זו אינה מגיעה לגורם המתאים, נודה לכם אם תפנו אותנו לגורם הנכון במערך.

מצידנו, נפעל לפי כל תנאי השימוש והסיווג שייקבעו, לא נציג את המוצר כמאושר, כממומן או כקשור למערך, ונשמח לספק פרטים טכניים נוספים על הארכיטקטורה ועל מנגנוני הפרטיות לפי הצורך.

תודה על הזמן ועל הפעילות החשובה להגנת הציבור.

בברכה,
[שם מלא]
[תפקיד]
[שם המיזם / הארגון]
[דוא"ל וטלפון]

---

## Accuracy notes on the draft

- **The privacy statement is scoped to the threat-list path (FR-25).** The AI
  message analysis (`/v1/analyze`) does send consented text to Anthropic, so a
  product-wide "nothing leaves" claim would be false.
- **"שם האתר בלבד" reflects D10 (2026-11-24).** Only the hostname reaches our
  server on this path. The letter doesn't claim that a hostname can't be
  personal.
- **Question 1 still mentions URL-level indicators.** It's an inquiry about what
  exists. Using URL-level data would need its own privacy assessment and
  authorisation, because FR-25 is hostname-only.
- **No Arabic support is claimed.** The app supports Hebrew and English; Arabic
  appears only as a campaign language under study.
- **The placeholders hold no personal details.** The sender fills them in.
