/// FR-33 (PRD Amendment 009): the common scam types in Israel.
///
/// General guidance written for this project. Every example is invented, and
/// its address uses a reserved name (`.example`) or a documentation IP range,
/// shown as plain text (Amendment 009 rule B.2). The text describes signs to
/// look for and never says a message without them is safe (Constitution IV).
library;

import 'package:phishguard/domain/guide/scam_type.dart';
import 'package:phishguard/domain/learn/localized_text.dart';

/// The scam types, in the order the guide lists them.
const List<ScamType> kScamTypes = <ScamType>[
  ScamType(
    id: 'parcel',
    title: LocalizedText(
      he: 'חבילה שמחכה לתשלום',
      en: 'A parcel waiting for a fee',
    ),
    summary: LocalizedText(
      he:
          'הודעה בשם חברת שליחויות או דואר ישראל שמבקשת תשלום קטן כדי לשחרר '
          'חבילה.',
      en:
          'A message in the name of a courier or Israel Post asking for a '
          'small '
          'fee to release a parcel.',
    ),
    example: LocalizedText(
      he:
          'החבילה שלך ממתינה במרכז המיון. לשחרור יש לשלם 9.90 ₪ עד מחר: '
          'https://parcel-release.example/pay',
      en:
          'Your parcel is waiting at the sorting centre. To release it, pay '
          '9.90 NIS by tomorrow: https://parcel-release.example/pay',
    ),
    signs: <LocalizedText>[
      LocalizedText(
        he: 'סכום קטן, כדי שלא תחשדו.',
        en: 'A small amount, so you will not suspect it.',
      ),
      LocalizedText(he: 'מועד אחרון קרוב.', en: 'A close deadline.'),
      LocalizedText(
        he: 'קישור לתשלום בתוך ההודעה.',
        en: 'A payment link inside the message.',
      ),
    ],
    steps: <LocalizedText>[
      LocalizedText(he: 'אל תלחצו על הקישור.', en: 'Do not tap the link.'),
      LocalizedText(
        he:
            'בדקו את מספר המשלוח באתר או באפליקציה הרשמיים, שאתם פותחים '
            'בעצמכם.',
        en:
            'Check the tracking number on the official site or app, which you '
            'open yourself.',
      ),
      LocalizedText(
        he: 'אם הזנתם פרטי כרטיס, התקשרו לחברת האשראי מיד.',
        en: 'If you entered card details, call your card company at once.',
      ),
    ],
  ),
  ScamType(
    id: 'fine',
    title: LocalizedText(
      he: 'דוח או חוב לרשות',
      en: 'A fine or a debt to an authority',
    ),
    summary: LocalizedText(
      he:
          'הודעה בשם המשטרה, רשות המסים או העירייה, עם איום בעיקול אם לא '
          'תשלמו מיד.',
      en:
          'A message in the name of the police, the tax authority or the city, '
          'threatening seizure unless you pay at once.',
    ),
    example: LocalizedText(
      he:
          'נרשם לחובתך חוב של 380 ₪. למניעת עיקול חשבון הבנק שלם היום: '
          'http://203.0.113.24/pay',
      en:
          'A debt of 380 NIS is recorded in your name. To prevent a seizure of '
          'your bank account, pay today: http://203.0.113.24/pay',
    ),
    signs: <LocalizedText>[
      LocalizedText(
        he: 'איום בעיקול או בקנס נוסף.',
        en: 'A threat of seizure or an extra fine.',
      ),
      LocalizedText(
        he: 'גוף רשמי ששולח קישור לתשלום בהודעה.',
        en: 'An official body sending a payment link by message.',
      ),
      LocalizedText(
        he: 'כתובת של מספרים במקום אתר ממשלתי.',
        en: 'An address made of numbers instead of a government site.',
      ),
    ],
    steps: <LocalizedText>[
      LocalizedText(
        he: 'אל תשלמו דרך ההודעה.',
        en: 'Do not pay through the message.',
      ),
      LocalizedText(
        he:
            'בדקו את החוב באתר הרשמי של הגוף או בטלפון שלו, שאתם מוצאים '
            'בעצמכם.',
        en:
            "Check the debt on the body's official site or phone line, which "
            'you find yourself.',
      ),
    ],
  ),
  ScamType(
    id: 'bank',
    title: LocalizedText(
      he: 'חשבון בנק או כרטיס שנחסם',
      en: 'A blocked bank account or card',
    ),
    summary: LocalizedText(
      he:
          'הודעה או שיחה "מהבנק" על פעילות חריגה, שמבקשת פרטי כרטיס, סיסמה '
          'או קוד.',
      en:
          'A message or call "from the bank" about unusual activity, asking '
          'for '
          'card details, a password or a code.',
    ),
    example: LocalizedText(
      he:
          'זוהתה פעילות חריגה בכרטיס שלך והוא הוקפא. לביטול ההקפאה אמתו את '
          'הפרטים: https://card-unfreeze.example',
      en:
          'Unusual activity was detected on your card and it has been frozen. '
          'To unfreeze it, verify your details: https://card-unfreeze.example',
    ),
    signs: <LocalizedText>[
      LocalizedText(
        he: 'הפחדה: "נחסם", "הוקפא".',
        en: 'Fear: "blocked", "frozen".',
      ),
      LocalizedText(
        he: 'בקשה לפרטי כרטיס, סיסמה או קוד שקיבלתם ב־SMS.',
        en: 'A request for card details, a password or a code you got by SMS.',
      ),
    ],
    steps: <LocalizedText>[
      LocalizedText(
        he: 'לעולם אל תמסרו קוד או סיסמה, גם לא למי שמציג את עצמו כנציג הבנק.',
        en:
            'Never give a code or a password, even to someone who says they '
            'are '
            'from the bank.',
      ),
      LocalizedText(
        he: 'התקשרו לבנק במספר שמופיע על גב הכרטיס.',
        en: 'Call the bank on the number on the back of your card.',
      ),
    ],
  ),
  ScamType(
    id: 'family',
    title: LocalizedText(
      he: '"היי אמא, זה המספר החדש שלי"',
      en: '"Hi Mom, this is my new number"',
    ),
    summary: LocalizedText(
      he: 'מישהו מתחזה לבן משפחה ממספר חדש ומבקש העברת כסף דחופה.',
      en:
          'Someone poses as a relative from a new number and asks for an '
          'urgent '
          'money transfer.',
    ),
    example: LocalizedText(
      he:
          'היי אבא, הטלפון שלי נפל למים וזה המספר החדש. אני צריך להעביר '
          'תשלום דחוף, תוכל לשלוח לי 1,800 ₪ בביט?',
      en:
          'Hi Dad, my phone fell in the water and this is my new number. I '
          'need '
          'to make an urgent payment, can you send me 1,800 NIS?',
    ),
    signs: <LocalizedText>[
      LocalizedText(
        he: 'מספר לא מוכר שטוען שהוא בן משפחה.',
        en: 'An unknown number claiming to be a relative.',
      ),
      LocalizedText(
        he: 'בקשה דחופה לכסף, בלי אפשרות לדבר בטלפון.',
        en: 'An urgent request for money, with no way to talk on the phone.',
      ),
    ],
    steps: <LocalizedText>[
      LocalizedText(
        he: 'התקשרו למספר הישן שאתם מכירים, או לבן משפחה אחר.',
        en: 'Call the old number you know, or another relative.',
      ),
      LocalizedText(
        he: 'שאלו שאלה שרק בן המשפחה האמיתי יודע לענות עליה.',
        en: 'Ask a question only the real relative could answer.',
      ),
    ],
  ),
  ScamType(
    id: 'prize',
    title: LocalizedText(
      he: 'זכייה בפרס או בהגרלה',
      en: 'A prize or a draw you won',
    ),
    summary: LocalizedText(
      he:
          'הודעה על זכייה בהגרלה שלא השתתפתם בה, עם בקשה לשלם "דמי משלוח" או '
          'למסור פרטים.',
      en:
          'A message about winning a draw you never entered, asking for a '
          '"delivery fee" or your details.',
    ),
    example: LocalizedText(
      he:
          'מזל טוב! נבחרת לזכות בשובר קנייה של 1,000 ₪. למימוש יש למלא פרטים '
          'עד הערב: https://voucher-winner.example',
      en:
          'Congratulations! You were chosen to win a 1,000 NIS voucher. To '
          'claim '
          'it, fill in your details by tonight: https://voucher-winner.example',
    ),
    signs: <LocalizedText>[
      LocalizedText(
        he: 'זכייה שלא ציפיתם לה.',
        en: 'A win you did not expect.',
      ),
      LocalizedText(
        he: 'צריך לשלם או למסור פרטים כדי לקבל את הפרס.',
        en: 'You must pay or give details to get the prize.',
      ),
    ],
    steps: <LocalizedText>[
      LocalizedText(
        he: 'אל תמלאו פרטים ואל תשלמו.',
        en: 'Do not fill in details or pay.',
      ),
      LocalizedText(
        he: 'אם הרשת אמיתית, בדקו באתר הרשמי שלה אם יש מבצע כזה.',
        en:
            'If the store is real, check on its official site whether such an '
            'offer exists.',
      ),
    ],
  ),
  ScamType(
    id: 'investment',
    title: LocalizedText(
      he: 'השקעה עם רווח מובטח',
      en: 'An investment with guaranteed returns',
    ),
    summary: LocalizedText(
      he: 'הצעה להשקעה, לעיתים בקריפטו, שמבטיחה רווח גבוה ומהיר בלי סיכון.',
      en:
          'An offer to invest, often in crypto, promising high, fast returns '
          'with no risk.',
    ),
    example: LocalizedText(
      he:
          'הצטרפו לקבוצת המשקיעים שלנו: רווח של 40% בחודש, מובטח. נותרו 3 '
          'מקומות: https://invest-club.example/join',
      en:
          "Join our investors' group: 40% a month, guaranteed. Only 3 places "
          'left: https://invest-club.example/join',
    ),
    signs: <LocalizedText>[
      LocalizedText(
        he: 'רווח "מובטח" וגבוה במיוחד.',
        en: 'An unusually high, "guaranteed" return.',
      ),
      LocalizedText(
        he: 'לחץ להחליט מהר: "נותרו מקומות אחרונים".',
        en: 'Pressure to decide fast: "last places left".',
      ),
      LocalizedText(
        he: 'פנייה בקבוצת וואטסאפ או ברשתות החברתיות.',
        en: 'An approach through a WhatsApp group or social media.',
      ),
    ],
    steps: <LocalizedText>[
      LocalizedText(
        he: 'אל תעבירו כסף ואל תתקינו אפליקציה שהם שולחים.',
        en: 'Do not send money or install an app they send you.',
      ),
      LocalizedText(
        he: 'בדקו אם הגוף מורשה באתר רשות ניירות ערך.',
        en:
            'Check whether the firm is licensed on the Israel Securities '
            "Authority's site.",
      ),
    ],
  ),
];

/// The scam type with [id], or `null` when there is none.
ScamType? scamTypeById(String id) {
  for (final type in kScamTypes) {
    if (type.id == id) {
      return type;
    }
  }
  return null;
}
