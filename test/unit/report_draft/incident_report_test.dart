// Feature 017 (FR-35): the text of a report draft.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/guide/scam_types.dart';
import 'package:phishguard/domain/report_draft/incident_content.dart';
import 'package:phishguard/domain/report_draft/incident_report.dart';

final DateTime day = DateTime(2026, 12, 8);

IncidentInput input({
  String typeId = 'parcel',
  IncidentChannel channel = IncidentChannel.sms,
  Set<IncidentAction> actions = const <IncidentAction>{},
  String amount = '',
  String sender = '',
  String link = '',
  String description = '',
}) => IncidentInput(
  date: day,
  typeId: typeId,
  channel: channel,
  actions: actions,
  amount: amount,
  sender: sender,
  link: link,
  description: description,
);

String he(IncidentInput i) => buildIncidentDraft(i, languageCode: 'he');
String en(IncidentInput i) => buildIncidentDraft(i, languageCode: 'en');

void main() {
  group('the fixed parts', () {
    test(
      'Hebrew draft has the title, the note, the date, type and channel',
      () {
        final text = he(input());
        final lines = text.split('\n');
        expect(lines.first, kDraftTitle.he);
        expect(lines[1], kDraftNote.he);
        expect(text, contains('תאריך האירוע: 08.12.2026'));
        expect(text, contains('סוג האירוע: חבילה שמחכה לתשלום'));
        expect(text, contains('איך יצרו קשר: הודעת SMS'));
        expect(text.trimRight().split('\n').last, kDraftFooter.he);
      },
    );

    test('English draft uses English labels and names', () {
      final text = en(input(typeId: 'bank', channel: IncidentChannel.call));
      expect(text.split('\n').first, kDraftTitle.en);
      expect(text, contains('Date of the incident: 08.12.2026'));
      expect(text, contains('How they made contact: Phone call'));
      expect(text, isNot(contains('תאריך')));
    });

    test('the date has two digits for day and month', () {
      expect(formatDraftDate(DateTime(2026, 1, 5)), '05.01.2026');
      expect(formatDraftDate(DateTime(2026, 11, 30)), '30.11.2026');
    });

    test('every scam type in the guide and "other" has a name', () {
      for (final type in kScamTypes) {
        expect(incidentTypeName(type.id).he, type.title.he);
      }
      expect(incidentTypeName(kOtherIncidentType), kOtherIncidentName);
      expect(incidentTypeName('no-such-type'), kOtherIncidentName);
    });

    test('every channel and action has text in both languages', () {
      for (final c in IncidentChannel.values) {
        expect(kIncidentChannelName[c]!.he, isNotEmpty);
        expect(kIncidentChannelName[c]!.en, isNotEmpty);
      }
      for (final a in IncidentAction.values) {
        expect(kIncidentActionText[a]!.he, isNotEmpty);
        expect(kIncidentActionText[a]!.en, isNotEmpty);
      }
    });
  });

  group('what happened', () {
    test('nothing marked says nothing was given or sent', () {
      expect(he(input()), contains('• ${kDraftNothingDone.he}'));
      expect(en(input()), contains('• ${kDraftNothingDone.en}'));
    });

    test('marked actions are listed, in a fixed order', () {
      final text = en(
        input(
          actions: <IncidentAction>{
            IncidentAction.sentMoney,
            IncidentAction.clickedLink,
          },
        ),
      );
      expect(text, contains('• I clicked a link'));
      expect(text, contains('• I sent money'));
      expect(
        text.indexOf('I clicked a link'),
        lessThan(text.indexOf('I sent money')),
      );
      expect(text, isNot(contains(kDraftNothingDone.en)));
    });
  });

  group('optional lines', () {
    test('are left out when empty', () {
      final text = he(input());
      expect(text, isNot(contains(kDraftSenderLabel.he)));
      expect(text, isNot(contains(kDraftLinkLabel.he)));
      expect(text, isNot(contains(kDraftAmountLabel.he)));
      expect(text, isNot(contains(kDraftDescriptionLabel.he)));
    });

    test('a blank amount, spaces only, or zero is no amount', () {
      for (final amount in <String>['', '  ', '0', '000']) {
        expect(
          he(input(amount: amount)),
          isNot(contains(kDraftAmountLabel.he)),
          reason: '"$amount"',
        );
      }
    });

    test('an amount preserves agorot and drops leading zeros', () {
      expect(cleanAmount('0350'), '350');
      expect(cleanAmount('1,200 ש"ח'), '1200');
      expect(cleanAmount('9.90'), '9.90');
      expect(cleanAmount('9,9'), '9.90');
      expect(cleanAmount('₪1,250.20'), '1250.20');
      expect(cleanAmount('0.05'), '0.05');
      expect(cleanAmount('0.00'), '');
      expect(cleanAmount('12345678901'), isNull);
      expect(cleanAmount('12.345'), isNull);
      expect(cleanAmount('-20'), isNull);
      expect(cleanAmount('1.2.3'), isNull);
      expect(cleanAmount('12a-3.4'), isNull);
      expect(he(input(amount: '350')), contains('סכום ששולם: 350 ₪'));
    });

    test('a phone number sender is kept as typed', () {
      expect(
        he(input(sender: '050-1234567')),
        contains('${kDraftSenderLabel.he}: 050-1234567'),
      );
    });

    test('a sender with letters is written so it cannot be tapped', () {
      expect(
        en(input(sender: 'support@bank-il.example')),
        contains("The sender's number or address: support@bank-il[.]example"),
      );
    });

    test('a link is defanged', () {
      final text = en(input(link: 'https://post-il.example/track?id=1'));
      expect(text, contains('hxxps://post-il[.]example/track?id=1'));
      expect(text, isNot(contains('https://')));
    });

    test('defang handles http, upper case and a bare domain', () {
      expect(defang('http://a.example'), 'hxxp://a[.]example');
      expect(defang('HTTPS://A.EXAMPLE'), 'hxxpS://A[.]EXAMPLE');
      expect(defang('bit.ly/abc'), 'bit[.]ly/abc');
    });
  });

  group('masking', () {
    test('a card number is replaced, with or without separators', () {
      for (final card in <String>[
        '4580123412341234',
        '4580 1234 1234 1234',
        '4580-1234-1234-1234',
      ]) {
        final text = he(
          input(description: 'שילמתי עם הכרטיס $card ביום ראשון'),
        );
        expect(text, contains(kDraftCardRemoved.he), reason: card);
        expect(text, isNot(contains('4580')), reason: card);
      }
    });

    test('a 9-digit ID number is replaced', () {
      final text = en(
        input(description: 'They asked for 123456789 and I sent it'),
      );
      expect(text, contains(kDraftIdRemoved.en));
      expect(text, isNot(contains('123456789')));
    });

    test('other digits stay: a phone number, a short code, an amount', () {
      final text = en(
        input(description: 'Called from 0501234567, code 4821, I paid 350'),
      );
      expect(text, contains('0501234567'));
      expect(text, contains('4821'));
      expect(text, contains('350'));
      expect(text, isNot(contains('removed')));
    });

    test('a 10-digit number is not mistaken for an ID', () {
      expect(
        maskSensitiveDigits('0501234567', languageCode: 'en'),
        '0501234567',
      );
    });

    test('12 digits are too few for a card, 20 too many', () {
      expect(
        maskSensitiveDigits('123412341234', languageCode: 'en'),
        '123412341234',
      );
      expect(
        maskSensitiveDigits('12341234123412341234', languageCode: 'en'),
        '12341234123412341234',
      );
    });

    test('mask IDs and cards in both sender and link before sharing', () {
      for (final number in ['123456789', '4580-1234-1234-1234']) {
        final text = en(input(sender: number, link: 'example.org/$number'));
        expect(text, isNot(contains(number)));
        expect(text, contains('example[.]org/'));
        final marker = number.length == 9 ? kDraftIdRemoved : kDraftCardRemoved;
        expect(marker.en.allMatches(text), hasLength(2));
      }
    });
  });

  group('cleaning', () {
    test('invisible and direction characters are removed', () {
      final marked =
          '${String.fromCharCode(0x202E)}hello${String.fromCharCode(0x2069)}';
      expect(cleanDraftText(marked, 50), 'hello');
    });

    test('one-line fields join lines and collapse spaces', () {
      expect(cleanDraftText('  a \n\n b\t c ', 50), 'a b c');
    });

    test('a description keeps its lines but not runs of blank ones', () {
      expect(
        cleanDraftText('a\r\n\r\n\r\n\r\nb', 50, keepLines: true),
        'a\n\nb',
      );
    });

    test('fields are cut to their limits', () {
      expect(
        cleanDraftText('x' * 500, kMaxSenderLength).length,
        kMaxSenderLength,
      );
      final long = he(input(description: 'ת' * 2000));
      expect('ת' * (kMaxDescriptionLength + 1), isNot(isIn(<String>[long])));
      expect(long.contains('ת' * kMaxDescriptionLength), isTrue);
      expect(long.contains('ת' * (kMaxDescriptionLength + 1)), isFalse);
    });

    test('the draft holds no direction control or zero-width character', () {
      final text = he(
        input(
          sender: '${String.fromCharCode(0x200F)}050-1234567',
          description: '${String.fromCharCode(0x202B)}שלום',
        ),
      );
      expect(
        RegExp('[\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]')
            .hasMatch(text),
        isFalse,
      );
    });
  });

  group('the draft claims', () {
    test('it never says the draft is anonymous or an official complaint', () {
      for (final text in <String>[he(input()), en(input())]) {
        expect(text, isNot(contains('אנונימי')));
        expect(text.toLowerCase(), isNot(contains('anonymous')));
      }
      expect(kDraftNote.he, contains('לא תלונה רשמית'));
      expect(kDraftNote.en, contains('not an official complaint'));
    });

    test('it only uses what was typed and fixed sentences', () {
      // A fully filled input: every line comes from the input or the tables.
      final text = en(
        input(
          typeId: 'fine',
          channel: IncidentChannel.email,
          actions: IncidentAction.values.toSet(),
          amount: '90',
          sender: 'a@b.example',
          link: 'https://x.example',
          description: 'My own words.',
        ),
      );
      expect(text, contains('My own words.'));
      expect(text.split('\n').where((l) => l.startsWith('• ')).length, 6);
    });
  });
}
