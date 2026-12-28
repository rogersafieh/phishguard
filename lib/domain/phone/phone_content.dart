/// Feature 016 (FR-34): the words the phone-number check shows, in Hebrew and
/// English.
///
/// Every sentence states a FACT about a number's format, or a limit of the
/// check. None says a number is a scam or that it is safe (Constitution IV).
/// Pure Dart.
library;

import 'package:phishguard/domain/learn/localized_text.dart';
import 'package:phishguard/domain/phone/phone_analysis.dart';

/// A short title for each kind of number.
const Map<PhoneKind, LocalizedText> kPhoneKindTitle =
    <PhoneKind, LocalizedText>{
      PhoneKind.israeliMobile: LocalizedText(
        he: 'מספר סלולרי ישראלי',
        en: 'Israeli mobile number',
      ),
      PhoneKind.israeliLandline: LocalizedText(
        he: 'מספר קווי ישראלי',
        en: 'Israeli landline number',
      ),
      PhoneKind.israeliVirtual: LocalizedText(
        he: 'מספר ישראלי שאינו קשור למקום (קידומת 07X)',
        en: 'Israeli number not tied to a place (07X)',
      ),
      PhoneKind.tollFree: LocalizedText(
        he: 'מספר חינם (1-800)',
        en: 'Toll-free number (1-800)',
      ),
      PhoneKind.sharedCost: LocalizedText(
        he: 'מספר שירות בחיוב מיוחד (1-700)',
        en: 'Business number with its own billing (1-700)',
      ),
      PhoneKind.premiumRate: LocalizedText(
        he: 'מספר בתעריף מיוחד (1-900)',
        en: 'Premium-rate number (1-900)',
      ),
      PhoneKind.shortServiceNumber: LocalizedText(
        he: 'מספר שירות קצר (מתחיל בכוכבית)',
        en: 'Short service number (starts with *)',
      ),
      PhoneKind.shortNumber: LocalizedText(he: 'מספר קצר', en: 'Short number'),
      PhoneKind.international: LocalizedText(
        he: 'מספר מחוץ לישראל',
        en: 'Number from outside Israel',
      ),
    };

/// The text of each finding, by its code.
const Map<String, LocalizedText> kPhoneFindingText = <String, LocalizedText>{
  'mobile': LocalizedText(
    he:
        'זו תבנית של מספר סלולרי בישראל. רוב ההודעות האישיות מגיעות ממספרים '
        'כאלה, '
        'וגם הודעות הונאה רבות, ולכן התבנית לא אומרת מי עומד מאחורי המספר.',
    en:
        'This is the format of a mobile number in Israel. Most personal '
        'messages come from numbers like this, and so do many scam messages, '
        'so the format does not say who is behind the number.',
  ),
  'landline': LocalizedText(
    he:
        'זו תבנית של מספר קווי שמשויך לאזור בישראל. גם למספר כזה אפשר להתקשר '
        'חזרה, אבל התבנית לא אומרת מי הבעלים שלו.',
    en:
        'This is the format of a landline tied to an area in Israel. The '
        'format does not say who owns it.',
  ),
  'virtual': LocalizedText(
    he:
        'קידומות 072 עד 079 אינן משויכות למקום מסוים. משתמשים בהן שירותי '
        'טלפוניה '
        'באינטרנט, עסקים ומוקדים. התבנית לבדה אינה סימן לבעיה, אבל אם הודעה '
        'מתיימרת להגיע מבנק או מגוף ממשלתי ומגיעה ממספר כזה, כדאי לאמת אותה.',
    en:
        'The prefixes 072 to 079 are not tied to a place. Internet telephony, '
        'businesses and call centres use them. The format alone is not a sign '
        'of a problem, but if a message claims to be from a bank or a '
        'government body and comes from a number like this, verify it.',
  ),
  'toll-free': LocalizedText(
    he:
        'מספרי 1-800 הם בדרך כלל חינם למתקשר. התבנית לא אומרת מי הבעלים של '
        'המספר.',
    en:
        'A 1-800 number is normally free for the caller. The format does not '
        'say who owns the number.',
  ),
  'shared-cost': LocalizedText(
    he:
        'מספרי 1-700 הם קווי שירות שיש להם כלל חיוב משלהם. בדקו את המחיר לפני '
        'שמתקשרים.',
    en:
        'A 1-700 number is a service line with its own billing rule. Check '
        'the price before you call.',
  ),
  'premium': LocalizedText(
    he:
        'מספרי 1-900 הם קווים בתעריף מיוחד, והשיחה עלולה לעלות יותר משיחה '
        'רגילה. '
        'בדקו את המחיר לפני שמתקשרים.',
    en:
        'A 1-900 number is a premium-rate line, and a call can cost more than '
        'a regular one. Check the price before you call.',
  ),
  'short-service': LocalizedText(
    he:
        'מספר שמתחיל בכוכבית הוא מספר שירות קצר, שחברות ושירותים בישראל '
        'משתמשים '
        'בו. כדי לדעת למי הוא שייך, חפשו אותו באתר הרשמי של הארגון.',
    en:
        'A number that starts with * is a short service number that companies '
        'and services in Israel use. To learn whose it is, look it up on the '
        "organisation's official website.",
  ),
  'short-number': LocalizedText(
    he:
        'מספר קצר, של 3 עד 6 ספרות. שירותי חירום, חברות ושירותי הודעות משתמשים '
        'במספרים כאלה. המספר לבדו לא מזהה את השולח.',
    en:
        'A short number of 3 to 6 digits. Emergency services, companies and '
        'messaging services use numbers like this. The number alone does not '
        'identify the sender.',
  ),
  'international': LocalizedText(
    he:
        'זה לא מספר ישראלי. הודעה שמתיימרת להגיע מדואר ישראל, מבנק או מהמשטרה '
        'אבל מגיעה ממספר זר ראויה לזהירות מיוחדת. גם חיוג חזרה למספר זר עלול '
        'להיות יקר.',
    en:
        'This is not an Israeli number. A message that claims to be from the '
        'Israel Post, a bank or the police but comes from a foreign number '
        'deserves extra care. Calling a foreign number back can also be '
        'expensive.',
  ),
  'extra-zero': LocalizedText(
    he:
        'המספר נכתב עם קידומת המדינה וגם עם 0 בתחילת המספר הארצי. ה-0 הוסר '
        'לצורך הבדיקה.',
    en:
        'The number was written with the country code and also with a 0 at '
        'the start of the national number. The 0 was dropped for the check.',
  ),
  'no-plus': LocalizedText(
    he: 'קידומת המדינה נכתבה בלי הסימן +. הוא נוסף לצורך הבדיקה.',
    en:
        'The country code was written without the + sign. It was added for '
        'the check.',
  ),
  'spoofing': LocalizedText(
    he:
        'אפשר לזייף את המספר שמופיע כשולח הודעה או שיחה, ולכן גם מספר שנראה '
        'לגיטימי אינו הוכחה. כדי לאמת, פנו לארגון במספר הרשמי שלו ולא למספר '
        'שבהודעה.',
    en:
        'The number shown as the sender of a message or call can be faked, so '
        'even a number that looks legitimate is not proof. To verify, contact '
        'the organisation on its official number, not the one in the message.',
  ),
  'format-only': LocalizedText(
    he:
        'הבדיקה קוראת רק את מבנה המספר. היא לא יודעת מי הבעלים, לא מחפשת את '
        'המספר ברשימות ולא שולחת אותו לשום מקום.',
    en:
        "The check reads only the number's format. It does not know who owns "
        'the number, does not look it up in any list and does not send it '
        'anywhere.',
  ),
};

/// Why a text could not be read.
const Map<PhoneProblem, LocalizedText>
kPhoneProblemText = <PhoneProblem, LocalizedText>{
  PhoneProblem.empty: LocalizedText(
    he: 'הקלידו או הדביקו מספר טלפון.',
    en: 'Type or paste a phone number.',
  ),
  PhoneProblem.tooLong: LocalizedText(
    he: 'הטקסט ארוך מדי למספר טלפון.',
    en: 'That is too long for a phone number.',
  ),
  PhoneProblem.invalidCharacters: LocalizedText(
    he:
        'מספר טלפון כולל ספרות, ולפעמים + בהתחלה, רווחים ומקפים. יש בטקסט '
        'תווים אחרים.',
    en:
        'A phone number has digits, and sometimes a + at the start, spaces '
        'and dashes. The text has other characters.',
  ),
  PhoneProblem.unrecognisedFormat: LocalizedText(
    he:
        'המספר לא תואם אף תבנית מוכרת בישראל. בדקו שהוא הוקלד נכון. אם הוא '
        'ממדינה אחרת, התחילו ב-+ ובקידומת המדינה.',
    en:
        'The number does not match any format known in Israel. Check that it '
        'was typed correctly. If it is from another country, start with + and '
        'the country code.',
  ),
};

/// Country names for the calling codes in [kNamedCountryCodes].
const Map<String, LocalizedText> kCountryNames = <String, LocalizedText>{
  '1': LocalizedText(he: 'ארצות הברית וקנדה', en: 'United States and Canada'),
  '7': LocalizedText(he: 'רוסיה וקזחסטן', en: 'Russia and Kazakhstan'),
  '20': LocalizedText(he: 'מצרים', en: 'Egypt'),
  '27': LocalizedText(he: 'דרום אפריקה', en: 'South Africa'),
  '30': LocalizedText(he: 'יוון', en: 'Greece'),
  '31': LocalizedText(he: 'הולנד', en: 'Netherlands'),
  '32': LocalizedText(he: 'בלגיה', en: 'Belgium'),
  '33': LocalizedText(he: 'צרפת', en: 'France'),
  '34': LocalizedText(he: 'ספרד', en: 'Spain'),
  '36': LocalizedText(he: 'הונגריה', en: 'Hungary'),
  '39': LocalizedText(he: 'איטליה', en: 'Italy'),
  '40': LocalizedText(he: 'רומניה', en: 'Romania'),
  '41': LocalizedText(he: 'שווייץ', en: 'Switzerland'),
  '43': LocalizedText(he: 'אוסטריה', en: 'Austria'),
  '44': LocalizedText(he: 'הממלכה המאוחדת', en: 'United Kingdom'),
  '45': LocalizedText(he: 'דנמרק', en: 'Denmark'),
  '46': LocalizedText(he: 'שוודיה', en: 'Sweden'),
  '47': LocalizedText(he: 'נורווגיה', en: 'Norway'),
  '48': LocalizedText(he: 'פולין', en: 'Poland'),
  '49': LocalizedText(he: 'גרמניה', en: 'Germany'),
  '52': LocalizedText(he: 'מקסיקו', en: 'Mexico'),
  '55': LocalizedText(he: 'ברזיל', en: 'Brazil'),
  '61': LocalizedText(he: 'אוסטרליה', en: 'Australia'),
  '62': LocalizedText(he: 'אינדונזיה', en: 'Indonesia'),
  '63': LocalizedText(he: 'הפיליפינים', en: 'Philippines'),
  '65': LocalizedText(he: 'סינגפור', en: 'Singapore'),
  '66': LocalizedText(he: 'תאילנד', en: 'Thailand'),
  '81': LocalizedText(he: 'יפן', en: 'Japan'),
  '82': LocalizedText(he: 'דרום קוריאה', en: 'South Korea'),
  '86': LocalizedText(he: 'סין', en: 'China'),
  '90': LocalizedText(he: 'טורקיה', en: 'Turkey'),
  '91': LocalizedText(he: 'הודו', en: 'India'),
  '92': LocalizedText(he: 'פקיסטן', en: 'Pakistan'),
  '212': LocalizedText(he: 'מרוקו', en: 'Morocco'),
  '234': LocalizedText(he: 'ניגריה', en: 'Nigeria'),
  '351': LocalizedText(he: 'פורטוגל', en: 'Portugal'),
  '353': LocalizedText(he: 'אירלנד', en: 'Ireland'),
  '357': LocalizedText(he: 'קפריסין', en: 'Cyprus'),
  '358': LocalizedText(he: 'פינלנד', en: 'Finland'),
  '380': LocalizedText(he: 'אוקראינה', en: 'Ukraine'),
  '961': LocalizedText(he: 'לבנון', en: 'Lebanon'),
  '962': LocalizedText(he: 'ירדן', en: 'Jordan'),
  '963': LocalizedText(he: 'סוריה', en: 'Syria'),
  '964': LocalizedText(he: 'עיראק', en: 'Iraq'),
  '966': LocalizedText(he: 'ערב הסעודית', en: 'Saudi Arabia'),
  '970': LocalizedText(he: 'השטחים הפלסטיניים', en: 'Palestinian territories'),
  '971': LocalizedText(he: 'איחוד האמירויות', en: 'United Arab Emirates'),
};
