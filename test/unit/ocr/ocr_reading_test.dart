// Feature 011: what is done to recognised text, and what is pointed out.
//
// The rule under test: the text is presented as read, never corrected. Only
// whitespace at line ends, blank-line runs and the engine's own direction
// marks change; every visible character, and so every letter of a link, stays.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/ocr/ocr_reading.dart';

String _char(int codePoint) => String.fromCharCode(codePoint);

void main() {
  final lrm = _char(0x200E);
  final rlm = _char(0x200F);

  group('tidyRecognisedText', () {
    test('trims line ends and collapses blank-line runs, nothing else', () {
      const raw =
          '  שלום  \r\nzero 0 o O, rn m  \n\n\n\nhttps://paypa1.example/x  ';
      expect(
        tidyRecognisedText(raw),
        // The whole text is trimmed too, so the first line loses its indent.
        'שלום\nzero 0 o O, rn m\n\nhttps://paypa1.example/x',
      );
    });

    test('removes the engine marks around a left-to-right word', () {
      final raw =
          'היכנסו ל-${lrm}https://netflix-billing.example/login$rlm היום';
      expect(
        tidyRecognisedText(raw),
        'היכנסו ל-https://netflix-billing.example/login היום',
      );
    });

    test('keeps every other invisible or direction character', () {
      // Not the engine's: if one ever appears, it is shown, not hidden.
      for (final codePoint in [0x200B, 0x202A, 0x202E, 0x2066, 0x2069]) {
        final raw = 'a${_char(codePoint)}b';
        expect(tidyRecognisedText(raw), raw, reason: 'U+$codePoint');
      }
    });

    test('withoutEngineMarks removes U+200E and U+200F only', () {
      expect(
        withoutEngineMarks('$lrm a $rlm b ${_char(0x202E)}'),
        ' a  b ${_char(0x202E)}',
      );
    });
  });

  group('linkLikeTokens', () {
    test('returns links exactly as read, confusable characters and all', () {
      const text =
          'Pay at https://rnicrosoft-login.example/verify?id=0O '
          'or www.paypa1.example now.';
      expect(linkLikeTokens(text), [
        'https://rnicrosoft-login.example/verify?id=0O',
        'www.paypa1.example',
      ]);
    });

    test('finds a bare address and keeps its punctuation as read', () {
      expect(linkLikeTokens('שלם כאן: parcel-pay.example/il.'), [
        'parcel-pay.example/il.',
      ]);
    });

    test('an e-mail address, a time or a plain word is not a link', () {
      expect(linkLikeTokens('info@post.example 12:30 שלום'), isEmpty);
    });

    test('each link once', () {
      expect(linkLikeTokens('bit.ly/x bit.ly/x'), ['bit.ly/x']);
    });
  });

  group('possiblySplitLinks: nothing is joined, the user is told', () {
    test('a link broken after a hyphen', () {
      const text = 'the release fee at https://parcel-\npay.example/il now';
      expect(possiblySplitLinks(text), ['https://parcel-']);
      // And the text keeps both halves as read.
      expect(linkLikeTokens(text), ['https://parcel-', 'pay.example/il']);
    });

    test('a link whose next line starts with another address', () {
      const text = 'היכנסו https://netflix-7\nbilling.example/login עוד היום';
      expect(possiblySplitLinks(text), ['https://netflix-7']);
    });

    test('a link that ends a sentence on its line is not flagged', () {
      const text = 'Visit https://post.example/track\nThank you';
      expect(possiblySplitLinks(text), isEmpty);
    });

    test('a blank line ends the paragraph', () {
      const text = 'https://parcel-\n\npay.example/il';
      expect(possiblySplitLinks(text), isEmpty);
    });
  });

  group('OcrReading', () {
    OcrReading reading(
      String text,
      List<(String, double)> words, {
      int mean = 90,
    }) => OcrReading(
      text: text,
      words: [for (final (t, c) in words) OcrWord(text: t, confidence: c)],
      meanConfidence: mean,
      duration: const Duration(milliseconds: 10),
      languages: OcrLanguage.values.toSet(),
    );

    test('uncertain words are listed once, in order, and located', () {
      final r = reading('שלם עכשיו ב-bit.ly/x עכשיו', [
        ('שלם', 96),
        ('עכשיו', 60),
        ('ב-bit.ly/x', 70),
        ('עכשיו', 60),
      ]);
      expect(r.uncertainWords, ['עכשיו', 'ב-bit.ly/x']);
      expect(r.uncertainRanges, const [
        TextRangeOf(4, 9),
        TextRangeOf(10, 20),
        TextRangeOf(21, 26),
      ]);
    });

    test('the threshold: below 75 is uncertain, 75 is not', () {
      expect(const OcrWord(text: 'a', confidence: 74.9).isUncertain, isTrue);
      expect(const OcrWord(text: 'a', confidence: 75).isUncertain, isFalse);
    });

    test('at most $kMaxListedUncertainWords uncertain words are listed', () {
      final words = [for (var i = 0; i < 50; i++) ('w$i', 10.0)];
      final r = reading(words.map((w) => w.$1).join(' '), words);
      expect(r.uncertainWords, hasLength(kMaxListedUncertainWords));
    });

    test('a poor reading and an empty one', () {
      expect(reading('x', [('x', 50)], mean: 59).isPoor, isTrue);
      expect(reading('x', [('x', 90)], mean: 60).isPoor, isFalse);
      expect(reading(' \n ', const []).isEmpty, isTrue);
    });

    test('Arabic is detected; Hebrew, English and a BOM are not', () {
      expect(reading('عاجل: طردك', const []).containsArabic, isTrue);
      expect(reading('דחוף: החבילה שלך', const []).containsArabic, isFalse);
      expect(
        reading('Urgent ${_char(0xFEFF)}', const []).containsArabic,
        isFalse,
      );
    });

    test('a misread icon with a stray Arabic letter or two is not Arabic', () {
      // Seen on the emulator: the status bar of a full-screen capture.
      final r = reading('יתות = ال 3:42\nהחשבון שלך הושעה', const []);
      expect(containsArabicScript(r.text), isTrue);
      expect(arabicLetterCount(r.text), 2);
      expect(r.containsArabic, isFalse);
      // Five letters is the server's own floor, and the notice's.
      expect(reading('ادفع ال', const []).containsArabic, isTrue);
    });

    test('toString never carries the text (NFR-07)', () {
      final r = reading('הסיסמה שלי 1234', [('1234', 90)]);
      expect(r.toString(), isNot(contains('1234')));
      expect(r.words.single.toString(), isNot(contains('1234')));
    });
  });
}
