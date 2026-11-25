# Feature 005 — consent and result wording (for gate G5)

**Status:** the owner approved the **direction** of this hostname-only wording
on 2026-11-25, with two corrections that are applied below. **Approval of the
final text (G5) isn't recorded.** This replaces the first M0 draft, which sent the full link, and
follows owner decisions D9 (option B) and D10 (hostname only) of 2026-11-24.
None of this text is in the app. It goes into the ARB files in 005-M4 and
renders nowhere before G9.

**Language rules:**

- Hebrew is the template locale (Constitution V); English is secondary.
- Placeholders appear in `{braces}`.
- `{host}`, `{value}` and `{unicode}` render LTR inside a bidi isolate, in a
  monospaced face. Source names render inside a bidi isolate.
- A source's category is shown **verbatim**, with a Hebrew gloss only where the
  source documents its own meaning.
- **Terminology:** *שם האתר* ("site name") is the user-facing word for
  *hostname* throughout. It's never shortened to "domain", because the full
  hostname, subdomains included, is what's checked.

**Copy rules this text obeys:**

- never *verified*, *confirmed*, *malicious* or *safe*; always *"listed by"*;
- absence is never reassurance;
- *unsupported* and *pending review* are never presented as "not found";
- the source is never implied to endorse PhishGuard (licence-register entry 1);
- **nothing claims that a site name can't contain personal details;**
- **every privacy statement is scoped to this check**, never to the whole app
  (owner correction, 2026-11-25). The AI analysis, for example, sends text to
  an AI provider under its own consent;
- **Cloudflare is named as our infrastructure provider**, and nothing is
  promised about processing or logging at the infrastructure level. Promises
  cover only what our own code does.

---

## 1. Home entry (S01, hidden until G9)

| Key | עברית | English |
|---|---|---|
| `intelEntryAction` | בדיקה מול רשימות איומים | Check against threat lists |
| `intelEntryHint` | בדיקה נפרדת: האם מקור מודיעין איומים רשם את שם האתר שבקישור. רק שם האתר נשלח, ורק לאחר אישורכם. | A separate check: has a threat-intelligence source listed the site name in a link? Only the site name is sent, and only after you confirm. |

---

## 2. Paste screen

| Key | עברית | English |
|---|---|---|
| `intelPasteTitle` | בדיקה מול רשימות איומים | Check against threat lists |
| `intelPasteInstruction` | הדביקו קישור, או הודעה שיש בה קישור. שם האתר יחולץ במכשיר שלכם, ושום דבר לא יישלח עד שתאשרו. | Paste a link, or a message that contains one. The site name is extracted on your device, and nothing is sent until you confirm. |
| `intelPasteFieldLabel` | קישור או הודעה | Link or message |
| `intelPasteContinue` | המשך | Continue |

### 2.1 Results decided on the device (nothing is sent)

| Key | עברית | English |
|---|---|---|
| `intelPasteNoLink` | לא נמצא קישור בטקסט. לא נשלח דבר. | No link was found in the text. Nothing was sent. |
| `intelPasteMalformed` | הקישור פגום, ולא ניתן לחלץ ממנו שם אתר. לא נשלח דבר. | The link is malformed, so no site name could be extracted from it. Nothing was sent. |
| `intelPasteUnsupportedScheme` | כאן אפשר לבדוק רק קישורים שמתחילים ב־http או ב־https. לא נשלח דבר. | Only links that start with http or https can be checked here. Nothing was sent. |
| `intelPasteIpLiteral` | הקישור מוביל לכתובת IP מספרית ולא לשם אתר, ולכן אי אפשר לבדוק אותו כאן. לא נשלח דבר. | The link leads to a numeric IP address, not a site name, so it can't be checked here. Nothing was sent. |
| `intelPasteHostNotProcessable` | לא ניתן לעבד במכשיר את שם האתר הזה באופן אמין, ולכן אי אפשר לבדוק אותו כאן. לא נשלח דבר. | This site name can't be processed reliably on the device, so it can't be checked here. Nothing was sent. |

`intelPasteHostNotProcessable` appears when the reference parser (ada, D11)
can't run on the device. A hostname that can't be normalised reliably is
rejected, never approximated. It's never shown for a malformed link.

### 2.2 Several links

| Key | עברית | English |
|---|---|---|
| `intelChooseTitle` | נמצאו כמה קישורים | Several links were found |
| `intelChooseInstruction` | בחרו שם אתר אחד לבדיקה. רק שם האתר שתבחרו יישלח. | Choose one site name to check. Only the one you choose will be sent. |
| `intelChooseNotCheckable` | קישורים שלא ניתן לבדוק מוצגים עם הסיבה לכך, ואי אפשר לבחור בהם. | Links that can't be checked are shown with the reason, and can't be chosen. |

Identical site names appear once. Each entry shows the site name only, never the
rest of the link.

---

## 3. Consent screen

| Key | עברית | English |
|---|---|---|
| `intelConsentTitle` | בדיקה מול רשימות איומים | Check against threat lists |
| `intelConsentHeading` | שם האתר שיישלח | The site name that will be sent |
| *(preview)* | The exact `hostname` value, read-only, LTR, monospaced, bidi-isolated | |
| `intelConsentUnicodeForm` | באותיות המקוריות: {unicode} | In its original letters: {unicode} |
| `intelConsentIdnNote` | שם האתר כולל תווים שאינם אותיות לטיניות, ולכן הוא נשלח בצורה המקודדת שלמעלה. אתרי התחזות משתמשים לעיתים באותיות דומות ממערכות כתב אחרות. | This site name contains characters that aren't Latin letters, so it's sent in the encoded form above. Impersonation sites sometimes use look-alike letters from other alphabets. |
| `intelConsentOnlyHost` | בבדיקה הזאת יישלח לשרת של PhishGuard רק שם האתר. שאר הקישור — הנתיב, הפרמטרים וכל מה שבא אחרי שם האתר — וגם ההודעה עצמה, יישארו במכשיר שלכם. | In this check, only the site name is sent to PhishGuard's server. The rest of the link — the path, the parameters and everything after the site name — and the message itself stay on your device. |
| `intelConsentPathLimitation` | מכיוון שנשלח רק שם האתר, הבדיקה אינה יכולה לזהות איום שנמצא רק בעמוד מסוים באתר שאנשים רבים משתמשים בו, כמו שירות אחסון או טפסים משותף. | Because only the site name is sent, the check can't identify a threat that's only on one page of a site many people use, such as a shared hosting or forms service. |
| `intelConsentHostSensitive` | גם שם אתר יכול לכלול פרטים אישיים, למשל שם או קוד מזהה בתחילתו. בדקו את שם האתר שלמעלה לפני האישור. | A site name can itself contain personal details, such as a name or an identifying code at its start. Check the site name above before you confirm. |
| `intelConsentSources` | הרשימות שייבדקו: {sources}. | Lists that will be checked: {sources}. |
| `intelConsentNoListOperators` | בבדיקה הזאת שם האתר לא יישלח למפעילי הרשימות. הקוד שלנו אינו שומר אותו ואינו רושם אותו ביומנים. | In this check, the site name isn't sent to the lists' operators. Our code doesn't store it or write it to logs. |
| `intelConsentInfrastructure` | השרת של PhishGuard פועל על Cloudflare, ספקית התשתית שלנו, ולכן שם האתר עובר דרך המערכות שלה בדרך לשרת. העיבוד שם כפוף לתנאים של Cloudflare. | PhishGuard's server runs on Cloudflare, our infrastructure provider, so the site name passes through Cloudflare's systems on its way to our server. Processing there is subject to Cloudflare's terms. |
| `intelConsentMeaning` | הופעה ברשימה פירושה שמקור חיצוני רשם את האתר — זו אינה הוכחה שהאתר זדוני. היעדר הופעה אינו אומר שהאתר בטוח: אתרים חדשים לרוב עדיין אינם רשומים. הרשימות עשויות להיות לא עדכניות או חלקיות, ואם כך נציין זאת. | Appearing on a list means an outside source has listed the site — it isn't proof that the site is malicious. Not appearing doesn't mean the site is safe: new sites often aren't listed yet. The lists may be out of date or partial, and if so we'll say so. |
| `intelConsentNotAffiliated` | מפרסמי הרשימות אינם קשורים ל־PhishGuard ואינם ממליצים עליה. | The lists' publishers aren't affiliated with PhishGuard and don't endorse it. |
| `intelConsentNoAi` | הבדיקה הזאת אינה משתמשת ב־AI. | This check doesn't use AI. |
| `intelConsentNothingSentYet` | שום דבר לא נשלח עד שתאשרו. | Nothing is sent until you confirm. |
| `intelConsentConfirm` | אישור ושליחת שם האתר לבדיקה | Confirm and send the site name for checking |
| `intelConsentCancel` | חזרה בלי לשלוח | Go back without sending |

`intelConsentUnicodeForm` and `intelConsentIdnNote` appear **only** when the
hostname contains an `xn--` label. The encoded form is primary because it's
exactly what's sent (security review S22).

---

## 4. Results

### 4.1 Standing notice (always shown first, for outcome `checked`)

| Key | עברית | English |
|---|---|---|
| `intelResultNotice` | זו בדיקה של שם האתר {host} מול רשימות של גורמים חיצוניים. הופעה ברשימה אינה הוכחה שהאתר זדוני, והיעדר הופעה אינו אומר שהוא בטוח. נבדק שם האתר בלבד, ולא העמוד המסוים שבקישור. | This is a check of the site name {host} against outside parties' lists. Appearing on a list isn't proof that the site is malicious, and not appearing doesn't mean it's safe. Only the site name was checked, not the specific page in the link. |

### 4.2 A match

| Key | עברית | English |
|---|---|---|
| `intelMatchHeading` | רשום ב־{source} | Listed by {source} |
| `intelMatchCategory` | הקטגוריה כפי שפרסם המקור: „{category}” | The category as the source published it: "{category}" |
| `intelMatchScopeDomain` | הרישום חל על {value} ועל כל תתי־הדומיינים שלו. | The listing covers {value} and all its subdomains. |
| `intelMatchScopeHost` | הרישום חל על שם האתר {value} בלבד. | The listing covers the site name {value} only. |
| `intelMatchViaParent` | שם האתר שבדקתם, {host}, נמצא תחת {value}. | The site name you checked, {host}, is under {value}. |
| `intelMatchSourceListedAt` | נרשם אצל המקור: {time} | Listed by the source: {time} |
| `intelMatchSourceListedUnknown` | המקור אינו מפרסם מתי נרשם האתר. | The source doesn't publish when it listed this site. |
| `intelMatchFirstObserved` | נקלט לראשונה ברשימה שלנו: {time} | First seen in our copy of the list: {time} |
| `intelMatchNotProof` | זהו מידע שמקורו ב־{source}, ולא קביעה שלנו שהאתר זדוני. | This information comes from {source}. It isn't our finding that the site is malicious. |

`intelMatchViaParent` appears only when `listedValue` differs from the checked
hostname, which is possible only for `domain_and_subdomains`.

### 4.3 Per-source state

| Key | עברית | English |
|---|---|---|
| `intelSourceChecked` | נבדק מול {source} (עודכן לאחרונה: {time}). | Checked against {source} (last updated: {time}). |
| `intelSourceNoMatch` | לא נמצא ב־{source}. זה אינו אומר שהאתר בטוח. | Not found in {source}. That doesn't mean the site is safe. |
| `intelSourceStale` | הרשימה של {source} לא עודכנה {age}, ולכן ייתכן שאינה כוללת רישומים חדשים. | {source}'s list hasn't been updated for {age}, so it may be missing recent listings. |
| `intelSourceIncomplete` | הרשימה של {source} חלקית כרגע: {reason} | {source}'s list is currently partial: {reason} |
| `intelReasonMassDelisting` | המקור הסיר רשומות רבות, וההסרה ממתינה לאימות. | The source removed many entries, and the removal is awaiting confirmation. |
| `intelReasonMassAddition` | המקור הוסיף רשומות רבות, והתוספת ממתינה לאימות. | The source added many entries, and the addition is awaiting confirmation. |
| `intelReasonResourceCap` | חלק מהרשימה לא נקלט. | Part of the list couldn't be loaded. |
| `intelSourcePendingReview` | ב־{source} יש מידע חדש שעשוי לנגוע לאתר הזה. המידע ממתין לבדיקה אנושית לפני שנציג אותו, ולכן איננו יכולים לומר שהאתר אינו ברשימה. | {source} has new information that may concern this site. It's awaiting human review before we show it, so we can't say the site isn't on this list. |
| `intelSourceUnavailable` | לא ניתן היה לבדוק מול {source} כרגע. | {source} couldn't be checked right now. |

- **Every applicable condition is shown.** Stale, incomplete and pending review
  can appear together.
- With `pending_review`, `intelSourceNoMatch` is **not** shown for that source.

### 4.4 Absence across every source

| Key | עברית | English |
|---|---|---|
| `intelNoMatchAnywhere` | שם האתר לא נמצא באף אחת מהרשימות שנבדקו. רשימות מתעדכנות באיחור, ולכן אין להסיק מכך שהאתר בטוח. | The site name wasn't found on any of the lists checked. Lists are updated with a delay, so don't conclude from this that the site is safe. |

Shown **only** when every enabled source was consulted, none matched, and none
reports `pending_review`. If any source was unavailable, its line is shown
instead, and this sentence isn't.

### 4.5 A site name that can't be checked (outcome `unsupported`)

| Key | עברית | English |
|---|---|---|
| `intelUnsupportedHeading` | לא ניתן לבדוק את שם האתר הזה | This site name can't be checked |
| `intelUnsupportedNotNoMatch` | זו אינה תוצאה של "לא נמצא": הבדיקה לא בוצעה כלל. | This isn't a "not found" result: the check wasn't carried out at all. |
| `intelUnsupportedIpLiteral` | הקישור מוביל לכתובת IP מספרית ולא לשם אתר. הרשימות שנבדקות כאן כוללות שמות אתרים בלבד. | The link leads to a numeric IP address, not a site name. The lists checked here contain site names only. |
| `intelUnsupportedNonLdh` | שם האתר כולל תווים שאינם מותרים בשמות אתרים רגילים, כמו קו תחתון. | The site name contains characters that aren't allowed in ordinary site names, such as an underscore. |
| `intelUnsupportedNoPublicSuffix` | הסיומת של שם האתר אינה סיומת ציבורית מוכרת, ולכן אין לו שם רשום שאפשר לבדוק. ייתכן שזה שם פנימי של רשת מסוימת. | The site name's ending isn't a recognised public suffix, so it has no registered name that can be checked. It may be a network's internal name. |
| `intelUnsupportedIsPublicSuffix` | {host} היא סיומת שאתרים רבים של בעלים שונים משתמשים בה, ולא אתר אחד, ולכן אין משמעות לבדוק אותה. | {host} is an ending used by many sites with different owners, not a single site, so checking it has no meaning. |

The heading and `intelUnsupportedNotNoMatch` always appear together with the
reason.

`intelUnsupportedIpLiteral` is a server-side defence. A correct client
classifies IP literals itself and sends nothing (`intelPasteIpLiteral`).

### 4.6 Failure and limits

| Key | עברית | English |
|---|---|---|
| `intelFailureNoFindings` | הבדיקה מול הרשימות לא הושלמה, ולכן לא מוצגים ממצאים. | The check against the lists wasn't completed, so no findings are shown. |
| `intelRequestRejected` | השרת לא קיבל את שם האתר, ולכן הבדיקה לא בוצעה. לא מוצגים ממצאים. | The server didn't accept the site name, so the check wasn't carried out. No findings are shown. |
| `intelRateLimited` | הגעתם למספר הבדיקות המותר מול הרשימות. נסו שוב בעוד {minutes} דקות. | You've reached the number of list checks allowed. Try again in {minutes} minutes. |

`intelRequestRejected` is shown for a 400. It's worded as a failure, never as
a result. **Corrected 2026-11-25:** a 400 *can* reach a correct client. The
server also checks every hostname with tr46 (security review S30), and tr46
refuses four kinds of right-to-left site name that ada 3.4.4 on the device
accepts (`idnaReferenceVectors` in the hostname contract). Example: a Hebrew
label that starts with a digit. Such a check fails explicitly and is never
shown as "not found".

`intelFailureNoFindings` is also shown for a 503, which means no list was
configured on the server (security review F1).

---

## 5. Points for your review

1. **"שם האתר" for *hostname*.** Plain, and used consistently. The alternative
   *שם המארח* is exact but unfamiliar to most users.
2. **The path limitation is stated twice**: at consent
   (`intelConsentPathLimitation`) and in every result (`intelResultNotice`).
3. **The sensitive-site-name warning** (`intelConsentHostSensitive`) is
   deliberately modest. It doesn't claim the risk is rare, or that it's
   absent.
4. **The IDN display**: the encoded form is primary and the Unicode form
   secondary, so what the user approves is exactly what's sent.
5. **`pending_review` copy** says that information exists and is under review.
   It says nothing about what the information is.
6. **The source category may not be in Hebrew.** It's shown verbatim. A Hebrew
   gloss is added only where the source documents what its category means.
7. **Relative ages** (`{age}`) render as Hebrew durations, rounded up, the same
   way FR-24's rate-limit wait is rounded.
8. **`intelPasteHostNotProcessable`** covers a device where the reference
   parser can't run. It's an explicit rejection, and nothing is sent.
9. **Revised 2026-11-25** for the owner's two corrections:
   - `intelConsentNoThirdParty` became `intelConsentNoListOperators`, scoped
     to this check and limited to our own code;
   - `intelConsentInfrastructure` is new, and names Cloudflare.
