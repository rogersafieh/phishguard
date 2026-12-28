/// Feature 017 (FR-35): the words of the report draft and its form, in Hebrew
/// and English. Pure Dart.
library;

import 'package:phishguard/domain/learn/localized_text.dart';
import 'package:phishguard/domain/report_draft/incident_report.dart';

/// The name shown for an incident that fits no scam type.
const LocalizedText kOtherIncidentName = LocalizedText(he: 'אחר', en: 'Other');

/// How contact was made.
const Map<IncidentChannel, LocalizedText> kIncidentChannelName =
    <IncidentChannel, LocalizedText>{
      IncidentChannel.sms: LocalizedText(he: 'הודעת SMS', en: 'SMS message'),
      IncidentChannel.whatsapp: LocalizedText(
        he: 'הודעת WhatsApp',
        en: 'WhatsApp message',
      ),
      IncidentChannel.call: LocalizedText(he: 'שיחת טלפון', en: 'Phone call'),
      IncidentChannel.email: LocalizedText(he: 'דוא"ל', en: 'Email'),
      IncidentChannel.other: LocalizedText(he: 'אחר', en: 'Other'),
    };

/// What the user did, in the first person, as the draft states it.
const Map<IncidentAction, LocalizedText> kIncidentActionText =
    <IncidentAction, LocalizedText>{
      IncidentAction.clickedLink: LocalizedText(
        he: 'לחצתי על קישור',
        en: 'I clicked a link',
      ),
      IncidentAction.installedApp: LocalizedText(
        he: 'התקנתי אפליקציה',
        en: 'I installed an app',
      ),
      IncidentAction.gaveDetails: LocalizedText(
        he: 'מסרתי פרטים אישיים (שם, מספר זהות, כתובת)',
        en: 'I gave personal details (name, ID number, address)',
      ),
      IncidentAction.enteredCard: LocalizedText(
        he: 'הזנתי פרטי כרטיס אשראי',
        en: 'I entered credit card details',
      ),
      IncidentAction.gaveCode: LocalizedText(
        he: 'מסרתי קוד חד-פעמי או סיסמה',
        en: 'I gave a one-time code or a password',
      ),
      IncidentAction.sentMoney: LocalizedText(
        he: 'העברתי כסף',
        en: 'I sent money',
      ),
    };

/// Said when the user marked nothing.
const LocalizedText kDraftNothingDone = LocalizedText(
  he: 'לא מסרתי פרטים ולא העברתי כסף',
  en: 'I did not give any details or send any money',
);

/// The first line of a draft.
const LocalizedText kDraftTitle = LocalizedText(
  he: 'טיוטת דיווח על ניסיון הונאה',
  en: 'Draft report of a scam attempt',
);

/// The second line: what the text is, and is not.
const LocalizedText kDraftNote = LocalizedText(
  he:
      'נוצרה ב-PhishGuard AI מהפרטים שהמשתמש הזין. זו טיוטה לעיון, לא תלונה '
      'רשמית.',
  en:
      'Created in PhishGuard AI from the details the user entered. A draft to '
      'review, not an official complaint.',
);

/// The last line of a draft.
const LocalizedText kDraftFooter = LocalizedText(
  he: 'לפני השליחה, ודאו שכל הפרטים נכונים.',
  en: 'Before you send it, check that every detail is right.',
);

/// Field labels inside the draft.
const LocalizedText kDraftDateLabel = LocalizedText(
  he: 'תאריך האירוע',
  en: 'Date of the incident',
);

/// Label for the incident type line.
const LocalizedText kDraftTypeLabel = LocalizedText(
  he: 'סוג האירוע',
  en: 'Type of incident',
);

/// Label for the contact channel line.
const LocalizedText kDraftChannelLabel = LocalizedText(
  he: 'איך יצרו קשר',
  en: 'How they made contact',
);

/// Label for the sender line.
const LocalizedText kDraftSenderLabel = LocalizedText(
  he: 'המספר או הכתובת של השולח',
  en: "The sender's number or address",
);

/// Label for the link line.
const LocalizedText kDraftLinkLabel = LocalizedText(
  he: 'קישור שהופיע (כתוב כך שאי אפשר ללחוץ עליו)',
  en: 'Link that appeared (written so it cannot be tapped)',
);

/// Label for the list of what happened.
const LocalizedText kDraftHappenedLabel = LocalizedText(
  he: 'מה קרה',
  en: 'What happened',
);

/// Label for the amount line.
const LocalizedText kDraftAmountLabel = LocalizedText(
  he: 'סכום ששולם',
  en: 'Amount paid',
);

/// Label for the free description.
const LocalizedText kDraftDescriptionLabel = LocalizedText(
  he: 'תיאור',
  en: 'Description',
);

/// What replaces a card-number-like digit run.
const LocalizedText kDraftCardRemoved = LocalizedText(
  he: '[מספר כרטיס הוסר]',
  en: '[card number removed]',
);

/// What replaces an ID-number-like digit run.
const LocalizedText kDraftIdRemoved = LocalizedText(
  he: '[מספר זהות הוסר]',
  en: '[ID number removed]',
);
