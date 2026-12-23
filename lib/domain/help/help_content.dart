/// FR-32 (PRD Amendment 009): what to do after a scam, and whom to call.
///
/// The official numbers come from this list only (Amendment 009 rule B.4).
/// They are the public numbers in Israel as of 2026-12-23. Pure Dart.
library;

import 'package:phishguard/domain/learn/localized_text.dart';

/// An official organisation the user can call.
class OfficialContact {
  /// Creates an official contact.
  const OfficialContact({
    required this.id,
    required this.number,
    required this.name,
    required this.whenToCall,
  });

  /// A stable identifier, used by widget keys.
  final String id;

  /// The number to dial: digits only.
  final String number;

  /// The organisation's name.
  final LocalizedText name;

  /// When to call it.
  final LocalizedText whenToCall;
}

/// The official numbers shown on the help screen.
const List<OfficialContact> kOfficialContacts = <OfficialContact>[
  OfficialContact(
    id: 'cyber',
    number: '119',
    name: LocalizedText(
      he: 'מערך הסייבר הלאומי',
      en: 'Israel National Cyber Directorate',
    ),
    whenToCall: LocalizedText(
      he: 'לדיווח על הונאה ברשת, הודעה חשודה או פריצה לחשבון, ולקבלת עזרה.',
      en:
          'To report an online scam, a suspicious message or a hacked account, '
          'and to get help.',
    ),
  ),
  OfficialContact(
    id: 'police',
    number: '100',
    name: LocalizedText(he: 'משטרת ישראל', en: 'Israel Police'),
    whenToCall: LocalizedText(
      he: 'אם הועבר כסף, נגנבו פרטים או שאיימו עליכם.',
      en: 'If money was sent, details were stolen, or you were threatened.',
    ),
  ),
];

/// The steps after a scam, in the order to take them.
const List<LocalizedText> kHelpSteps = <LocalizedText>[
  LocalizedText(
    he: 'הפסיקו את הקשר: אל תענו, אל תלחצו על קישורים ואל תמסרו עוד פרטים.',
    en: 'Stop all contact: do not reply, tap links or give any more details.',
  ),
  LocalizedText(
    he: 'אם מסרתם פרטי כרטיס או חשבון בנק, התקשרו לבנק מיד וחסמו את הכרטיס.',
    en:
        'If you gave card or bank details, call your bank now and block the '
        'card.',
  ),
  LocalizedText(
    he: 'אם מסרתם סיסמה או קוד, החליפו את הסיסמה והפעילו אימות דו־שלבי.',
    en:
        'If you gave a password or a code, change the password and turn on '
        'two-step verification.',
  ),
  LocalizedText(
    he: 'דווחו למערך הסייבר הלאומי בטלפון 119.',
    en: 'Report it to the Israel National Cyber Directorate on 119.',
  ),
  LocalizedText(
    he: 'אם הועבר כסף, הגישו תלונה במשטרה.',
    en: 'If money was sent, file a complaint with the police.',
  ),
  LocalizedText(
    he: 'ספרו לבני המשפחה, כדי שגם הם יזהו את ההונאה.',
    en: 'Tell your family, so they can recognise the scam too.',
  ),
];
