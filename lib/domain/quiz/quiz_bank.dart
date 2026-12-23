/// FR-31 (PRD Amendment 009): the scam quiz's questions.
///
/// Every message here is invented for the quiz (Amendment 009 rule B.2). The
/// addresses use reserved names (`.example`, `example.com`) and a documentation
/// IP range (203.0.113.0/24), so none of them can lead anywhere. They are shown
/// as plain text, never as links.
///
/// The explanations describe signs to look for. None says that a message
/// without them is safe (Constitution IV): even the legitimate ones remind the
/// user to verify through an official channel when in doubt.
library;

import 'package:phishguard/domain/learn/localized_text.dart';
import 'package:phishguard/domain/quiz/quiz_question.dart';

/// The questions, in the order they are asked.
const List<QuizQuestion> kQuizQuestions = <QuizQuestion>[
  QuizQuestion(
    id: 'parcel-fee',
    message: LocalizedText(
      he:
          'דואר ישראל: החבילה שלך מעוכבת בגלל דמי משלוח של 7.90 ₪. '
          'יש להסדיר את התשלום עד היום: https://israelpost-fee.example/pay',
      en:
          'Israel Post: your parcel is on hold because of a 7.90 NIS delivery '
          'fee. Pay by today: https://israelpost-fee.example/pay',
    ),
    isScam: true,
    explanation: LocalizedText(
      he:
          'זו הונאה נפוצה. הסכום קטן כדי שלא תחשדו, והמטרה היא שתזינו פרטי '
          'כרטיס אשראי באתר מזויף.',
      en:
          'A common scam. The amount is small so you will not suspect it; the '
          'goal is to get your card details on a fake site.',
    ),
    signs: <LocalizedText>[
      LocalizedText(
        he: 'לחץ זמן: "עד היום".',
        en: 'Time pressure: "by today".',
      ),
      LocalizedText(
        he: 'בקשה לתשלום דרך קישור בהודעה.',
        en: 'A request to pay through a link in the message.',
      ),
      LocalizedText(
        he: 'הכתובת אינה האתר הרשמי של דואר ישראל.',
        en: "The address is not Israel Post's official site.",
      ),
    ],
  ),
  QuizQuestion(
    id: 'dentist-reminder',
    message: LocalizedText(
      he:
          'תזכורת: התור שלך במרפאת השיניים מחר בשעה 10:30. '
          'לביטול התור השיבו 1.',
      en:
          'Reminder: your dental appointment is tomorrow at 10:30. '
          'Reply 1 to cancel.',
    ),
    isScam: false,
    explanation: LocalizedText(
      he:
          'זו כנראה הודעה לגיטימית: אין קישור, אין בקשה לכסף או לפרטים, והיא '
          'מתאימה לתור שקבעתם. אם לא קבעתם תור, התקשרו למרפאה במספר שאתם '
          'מכירים.',
      en:
          'Most likely legitimate: no link, no request for money or details, '
          'and '
          'it matches an appointment you made. If you made none, call the '
          'clinic '
          'on a number you already know.',
    ),
    signs: <LocalizedText>[
      LocalizedText(
        he: 'אין קישור ואין בקשה לתשלום.',
        en: 'No link and no payment request.',
      ),
      LocalizedText(he: 'אין לחץ או איום.', en: 'No pressure or threat.'),
    ],
  ),
  QuizQuestion(
    id: 'traffic-fine',
    message: LocalizedText(
      he:
          'משטרת ישראל: נרשם לחובתך דוח תנועה. כדי להימנע מעיקול שלם מיד: '
          'http://203.0.113.7/fine',
      en:
          'Israel Police: a traffic fine has been issued in your name. To '
          'avoid '
          'seizure, pay now: http://203.0.113.7/fine',
    ),
    isScam: true,
    explanation: LocalizedText(
      he:
          'גוף רשמי לא שולח קישור לתשלום עם איום בעיקול. הכתובת היא מספרים '
          '(כתובת IP) במקום שם של אתר, ובלי https.',
      en:
          'An official body does not text a payment link with a seizure '
          'threat. '
          'The address is numbers (an IP address) instead of a site name, '
          'without https.',
    ),
    signs: <LocalizedText>[
      LocalizedText(he: 'איום: "עיקול".', en: 'A threat: "seizure".'),
      LocalizedText(he: 'דחיפות: "שלם מיד".', en: 'Urgency: "pay now".'),
      LocalizedText(
        he: 'כתובת IP במקום שם של אתר.',
        en: 'An IP address instead of a site name.',
      ),
    ],
  ),
  QuizQuestion(
    id: 'hi-mom',
    message: LocalizedText(
      he:
          'היי אמא, זה המספר החדש שלי, הטלפון נשבר. את יכולה להעביר לי '
          '2,400 ₪ דחוף? אסביר אחר כך.',
      en:
          'Hi Mom, this is my new number, my phone broke. Can you transfer me '
          "2,400 NIS urgently? I'll explain later.",
    ),
    isScam: true,
    explanation: LocalizedText(
      he:
          'הונאת "היי אמא": מתחזים לבן משפחה ממספר חדש. התקשרו למספר הישן '
          'שאתם מכירים לפני שאתם מעבירים כסף.',
      en:
          'The "Hi Mom" scam: someone poses as a relative from a new number. '
          'Call the old number you know before sending any money.',
    ),
    signs: <LocalizedText>[
      LocalizedText(he: 'מספר חדש ולא מוכר.', en: 'A new, unknown number.'),
      LocalizedText(
        he: 'בקשה דחופה להעברת כסף.',
        en: 'An urgent request for money.',
      ),
      LocalizedText(
        he: 'הסבר נדחה ל"אחר כך".',
        en: 'The explanation is put off until "later".',
      ),
    ],
  ),
  QuizQuestion(
    id: 'otp-code',
    message: LocalizedText(
      he: 'קוד האימות שלך הוא 482913. אל תמסרו אותו לאף אחד, גם לא לנציג שלנו.',
      en:
          'Your verification code is 482913. Do not give it to anyone, not '
          'even '
          'to our staff.',
    ),
    isScam: false,
    explanation: LocalizedText(
      he:
          'זו הודעה לגיטימית אם ביקשתם קוד הרגע. אם לא ביקשתם, ייתכן שמישהו '
          'מנסה להיכנס לחשבון שלכם: אל תמסרו את הקוד לאף אחד שמבקש אותו.',
      en:
          'Legitimate if you just asked for a code. If you did not, someone '
          'may '
          'be trying to get into your account: never give the code to anyone '
          'who asks for it.',
    ),
    signs: <LocalizedText>[
      LocalizedText(he: 'אין קישור.', en: 'No link.'),
      LocalizedText(
        he: 'ההודעה עצמה מזהירה לא למסור את הקוד.',
        en: 'The message itself warns you not to share the code.',
      ),
    ],
  ),
  QuizQuestion(
    id: 'bank-locked',
    message: LocalizedText(
      he:
          'הבנק שלך: זוהתה פעילות חריגה וחשבונך נחסם. לשחרור החשבון אמתו את '
          'פרטי הכרטיס: https://bank-secure-verify.example',
      en:
          'Your bank: unusual activity was detected and your account is '
          'blocked. '
          'To unblock it, verify your card details: '
          'https://bank-secure-verify.example',
    ),
    isScam: true,
    explanation: LocalizedText(
      he:
          'בנק לא מבקש פרטי כרטיס דרך קישור בהודעה. אם אתם מודאגים, התקשרו '
          'למספר שמופיע על גב הכרטיס.',
      en:
          'A bank does not ask for card details through a link in a message. '
          'If '
          'you are worried, call the number on the back of your card.',
    ),
    signs: <LocalizedText>[
      LocalizedText(
        he: 'הפחדה: "חשבונך נחסם".',
        en: 'Fear: "your account is blocked".',
      ),
      LocalizedText(he: 'בקשה לפרטי כרטיס.', en: 'A request for card details.'),
      LocalizedText(
        he: 'שם הבנק לא מופיע, והכתובת אינה של בנק.',
        en: "No bank is named, and the address is not a bank's.",
      ),
    ],
  ),
  QuizQuestion(
    id: 'electricity-bill',
    message: LocalizedText(
      he:
          'שלום, החשבונית לחודש נובמבר זמינה באזור האישי באתר ובאפליקציה. '
          'אין צורך להשיב להודעה זו.',
      en:
          'Hello, your November bill is available in your personal area on the '
          'website and in the app. No need to reply to this message.',
    ),
    isScam: false,
    explanation: LocalizedText(
      he:
          'כנראה לגיטימית: אין קישור, אין דחיפות, וההודעה מפנה אתכם לאתר '
          'ולאפליקציה שאתם כבר מכירים. היכנסו אליהם בעצמכם, לא דרך הודעה.',
      en:
          'Most likely legitimate: no link, no urgency, and it sends you to '
          'the '
          'website and app you already know. Open them yourself, not from a '
          'message.',
    ),
    signs: <LocalizedText>[
      LocalizedText(he: 'אין קישור בהודעה.', en: 'No link in the message.'),
      LocalizedText(
        he: 'אין בקשה לתשלום מיידי.',
        en: 'No request for immediate payment.',
      ),
    ],
  ),
  QuizQuestion(
    id: 'prize',
    message: LocalizedText(
      he:
          'מזל טוב! זכית בטלפון חדש בהגרלה של רשת הסופרים. לקבלת הפרס יש לשלם '
          '19 ₪ דמי משלוח: https://prize-claim.example/win',
      en:
          "Congratulations! You won a new phone in the supermarket chain's "
          'draw. To get your prize, pay a 19 NIS delivery fee: '
          'https://prize-claim.example/win',
    ),
    isScam: true,
    explanation: LocalizedText(
      he: 'זכייה בהגרלה שלא השתתפתם בה, ועוד בתשלום, היא סימן מובהק להונאה.',
      en:
          'Winning a draw you never entered, and having to pay for it, is a '
          'clear '
          'sign of a scam.',
    ),
    signs: <LocalizedText>[
      LocalizedText(
        he: 'זכייה שלא ציפיתם לה.',
        en: 'A win you did not expect.',
      ),
      LocalizedText(
        he: 'תשלום כדי לקבל פרס.',
        en: 'Paying to receive a prize.',
      ),
      LocalizedText(
        he: 'קישור לאתר לא מוכר.',
        en: 'A link to an unknown site.',
      ),
    ],
  ),
  QuizQuestion(
    id: 'order-shipped',
    message: LocalizedText(
      he:
          'ההזמנה שלך מספר 55821 נשלחה. מועד מסירה משוער: יום חמישי. '
          'אפשר לעקוב באפליקציה של החנות.',
      en:
          'Your order no. 55821 has shipped. Estimated delivery: Thursday. '
          'You can '
          "track it in the store's app.",
    ),
    isScam: false,
    explanation: LocalizedText(
      he:
          'כנראה לגיטימית, אם באמת הזמנתם: אין קישור ואין בקשה לשלם. בדקו את '
          'מספר ההזמנה באפליקציה של החנות.',
      en:
          'Most likely legitimate if you did order something: no link and no '
          "payment request. Check the order number in the store's app.",
    ),
    signs: <LocalizedText>[
      LocalizedText(he: 'אין קישור ואין תשלום.', en: 'No link and no payment.'),
      LocalizedText(
        he: 'אפשר לאמת את מספר ההזמנה בעצמכם.',
        en: 'You can check the order number yourself.',
      ),
    ],
  ),
  QuizQuestion(
    id: 'crypto-bot',
    message: LocalizedText(
      he:
          'השקעה בטוחה: הכפילו את הכסף תוך 30 יום עם בוט מסחר בקריפטו. נשארו '
          'מקומות אחרונים, הצטרפו עכשיו: https://crypto-bot.example/join',
      en:
          'Safe investment: double your money in 30 days with a crypto trading '
          'bot. Last places left, join now: https://crypto-bot.example/join',
    ),
    isScam: true,
    explanation: LocalizedText(
      he:
          'אין השקעה שמבטיחה רווח כפול בלי סיכון. "מקומות אחרונים" נועד ללחוץ '
          'עליכם להחליט מהר.',
      en:
          'No investment guarantees double returns with no risk. "Last '
          'places" is '
          'there to rush your decision.',
    ),
    signs: <LocalizedText>[
      LocalizedText(
        he: 'הבטחה לרווח גבוה ובטוח.',
        en: 'A promise of high, safe returns.',
      ),
      LocalizedText(
        he: 'לחץ: "מקומות אחרונים".',
        en: 'Pressure: "last places left".',
      ),
    ],
  ),
];
