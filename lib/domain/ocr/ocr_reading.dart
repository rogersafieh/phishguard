/// What on-device text recognition read from a picture (FR-05, PRD
/// Amendment 008).
///
/// Pure Dart, no Flutter imports. The rule for everything here: **the text is
/// presented as read, never as verified, and never corrected.** The only
/// changes made to Tesseract's output are whitespace at the ends of lines, runs
/// of blank lines, and the engine's own direction marks ([tidyRecognisedText],
/// [withoutEngineMarks]). Every visible character inside a line, and so every
/// letter of a link, stays exactly as recognised, however wrong it may be.
/// The helpers below only point at what deserves a second look.
library;

import 'package:flutter/foundation.dart' show immutable;

/// The languages the bundled models read, in the order the engine gets them.
enum OcrLanguage {
  /// Hebrew (`heb.traineddata`).
  hebrew('heb'),

  /// Arabic (`ara.traineddata`).
  arabic('ara'),

  /// English (`eng.traineddata`).
  english('eng');

  OcrLanguage(this.code);

  /// Tesseract's language code.
  final String code;
}

/// Words below this confidence (Tesseract's 0 to 100) are marked uncertain.
const double kUncertainWordConfidence = 75;

/// A whole reading below this mean confidence is called hard to read.
const int kPoorReadingConfidence = 60;

/// At most this many uncertain words are listed.
const int kMaxListedUncertainWords = 30;

/// The Arabic notice needs at least this many Arabic letters: the server's own
/// floor before Arabic can change a result (UNSUPPORTED_ABSOLUTE_FLOOR in
/// server/src/providers/language_scope.ts).
const int kArabicNoticeMinLetters = 5;

/// One recognised word and how sure the engine was of it.
@immutable
class OcrWord {
  /// Creates an [OcrWord].
  const OcrWord({required this.text, required this.confidence});

  /// The word as recognised.
  final String text;

  /// Tesseract's confidence, 0 to 100. Never shown as a number (Principle IV).
  final double confidence;

  /// Whether the word deserves a second look.
  bool get isUncertain => confidence < kUncertainWordConfidence;

  /// Omits [text]: a word is part of the user's message (NFR-07).
  @override
  String toString() => 'OcrWord(confidence: $confidence)';
}

/// One completed reading of one picture.
@immutable
class OcrReading {
  /// Creates an [OcrReading]; [text] is tidied with [tidyRecognisedText].
  OcrReading({
    required String text,
    required this.words,
    required this.meanConfidence,
    required this.duration,
    required this.languages,
    this.inverted = false,
    this.upscaled = false,
    this.secondReading = false,
    this.keptSecondReading = false,
  }) : text = tidyRecognisedText(text);

  /// The recognised text, as read (whitespace tidied only).
  final String text;

  /// Every recognised word in reading order, with its confidence.
  final List<OcrWord> words;

  /// Tesseract's mean confidence for the page, 0 to 100.
  final int meanConfidence;

  /// How long the recognition took on the phone.
  final Duration duration;

  /// The languages the engine was given.
  final Set<OcrLanguage> languages;

  /// Whether the picture was inverted first (light text on a dark background).
  final bool inverted;

  /// Whether the picture was enlarged first (small text).
  final bool upscaled;

  /// Whether a second, smaller reading was made (Arabic among [languages]).
  final bool secondReading;

  /// Whether the second reading was kept, holding more confidently read text.
  final bool keptSecondReading;

  /// Whether nothing readable was found.
  bool get isEmpty => text.isEmpty;

  /// Whether the whole picture was hard to read.
  bool get isPoor => meanConfidence < kPoorReadingConfidence;

  /// The words that deserve a second look, each once, in reading order.
  List<String> get uncertainWords {
    final seen = <String>{};
    return [
      for (final word in words)
        if (word.isUncertain && seen.add(word.text)) word.text,
    ].take(kMaxListedUncertainWords).toList();
  }

  /// Ranges of [text] holding the uncertain words, for marking them.
  List<TextRangeOf> get uncertainRanges =>
      _rangesOf(text, words, (word) => word.isUncertain);

  /// Link-like tokens in [text], exactly as read (see [linkLikeTokens]).
  List<String> get links => linkLikeTokens(text);

  /// Links that may continue on the next line (see [possiblySplitLinks]).
  List<String> get possiblySplit => possiblySplitLinks(text);

  /// Whether the text holds Arabic (Constitution V: the AI check does not
  /// examine Arabic, and the screen must say so): at least
  /// [kArabicNoticeMinLetters] Arabic letters, so that a misread status-bar
  /// icon or two does not raise the notice on a Hebrew screenshot.
  bool get containsArabic => arabicLetterCount(text) >= kArabicNoticeMinLetters;

  /// Omits [text] (NFR-07).
  @override
  String toString() =>
      'OcrReading(words: ${words.length}, meanConfidence: $meanConfidence)';
}

/// A half-open range `[start, end)` of a string.
@immutable
class TextRangeOf {
  /// Creates a [TextRangeOf].
  const TextRangeOf(this.start, this.end);

  /// First index.
  final int start;

  /// One past the last index.
  final int end;

  @override
  bool operator ==(Object other) =>
      other is TextRangeOf && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => '[$start, $end)';
}

/// Removes whitespace at the end of each line, collapses three or more line
/// breaks into two, and removes the engine's direction marks
/// ([withoutEngineMarks]). No visible character inside a line changes.
String tidyRecognisedText(String raw) {
  final lines = withoutEngineMarks(raw)
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split('\n')
      .map((line) => line.trimRight())
      .join('\n');
  return lines.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

/// Removes U+200E and U+200F, the marks Tesseract puts around a word whose
/// direction differs from its line's.
///
/// A picture cannot show an invisible character, so these marks are never the
/// message's: they are the engine's. Kept, they would sit next to every
/// English word and link in a Hebrew or Arabic line, and the link check would
/// report hidden direction characters that the message never had.
String withoutEngineMarks(String text) => text.replaceAll(_engineMarks, '');

final RegExp _engineMarks = RegExp(
  '[${String.fromCharCode(0x200E)}${String.fromCharCode(0x200F)}]',
);

/// Link-like tokens that end a line and may continue on the next one: the
/// token ends in a character an address can break after, or the next line
/// starts with another link-like token. Chat apps wrap long addresses, so the
/// picture itself may show one address on two lines.
///
/// Nothing is joined: the user is told to check the whole address against the
/// picture.
List<String> possiblySplitLinks(String text) {
  final lines = text.split('\n');
  final result = <String>[];
  for (var i = 0; i < lines.length - 1; i++) {
    final next = lines[i + 1].trim();
    if (next.isEmpty) {
      continue; // A blank line ends the paragraph.
    }
    final last = lines[i].trim().split(_whitespace).last;
    if (linkLikeTokens(last).isEmpty) {
      continue;
    }
    final breaksAfter = _breakableEnd.hasMatch(last);
    final nextIsLink = linkLikeTokens(next.split(_whitespace).first).isNotEmpty;
    if ((breaksAfter || nextIsLink) && !result.contains(last)) {
      result.add(last);
    }
  }
  return result;
}

final RegExp _whitespace = RegExp(r'\s+');

/// Characters a wrapped address can break after.
final RegExp _breakableEnd = RegExp(r'[-/._=?&%#~+]$');

/// Tokens of [text] that look like a link or a web address, exactly as they
/// appear (nothing trimmed, nothing corrected), each once.
///
/// Broader than the link check's own extractor on purpose: a picture often
/// shows an address without `https://`, and every such token is one the user
/// should compare with the picture.
List<String> linkLikeTokens(String text) {
  final seen = <String>{};
  final result = <String>[];
  for (final token in text.split(RegExp(r'\s+'))) {
    final core = token
        .replaceAll(RegExp(r'''^[(\[{<"'«]+'''), '')
        .replaceAll(RegExp(r'''[.,;:!?)\]}>"'»]+$'''), '');
    if (core.isEmpty) {
      continue;
    }
    final lower = core.toLowerCase();
    final looksLikeLink =
        lower.contains('://') ||
        lower.startsWith('www.') ||
        _bareAddress.hasMatch(core);
    if (looksLikeLink && seen.add(token)) {
      result.add(token);
    }
  }
  return result;
}

/// `label.tld` with an optional path, the last label two or more Latin
/// letters: `bit.ly/x`, `parcel-pay.example/il`. Not an e-mail address.
final RegExp _bareAddress = RegExp(
  r'^[^\s/@]+\.[A-Za-z]{2,}(?:[/?#:][^\s]*)?$',
);

/// Whether [text] holds a letter of the Arabic script.
bool containsArabicScript(String text) => _arabic.hasMatch(text);

/// How many letters of the Arabic script [text] holds.
int arabicLetterCount(String text) => _arabic.allMatches(text).length;

/// The Arabic script's blocks: U+0600 to U+06FF, U+0750 to U+077F, U+08A0
/// to U+08FF, and the presentation forms U+FB50 to U+FDFF and U+FE70 to
/// U+FEFC (U+FEFF, the byte order mark, is not a letter). Built from code
/// points, so this source holds no Arabic letter.
final RegExp _arabic = RegExp(
  '[${_span(0x0600, 0x06FF)}${_span(0x0750, 0x077F)}${_span(0x08A0, 0x08FF)}'
  '${_span(0xFB50, 0xFDFF)}${_span(0xFE70, 0xFEFC)}]',
);

String _span(int from, int to) =>
    '${String.fromCharCode(from)}-${String.fromCharCode(to)}';

/// Finds each of [words] in [text] in order, and returns the ranges of those
/// matching [select]. A word that cannot be found is skipped.
List<TextRangeOf> _rangesOf(
  String text,
  List<OcrWord> words,
  bool Function(OcrWord) select,
) {
  final ranges = <TextRangeOf>[];
  var cursor = 0;
  for (final word in words) {
    if (word.text.isEmpty) {
      continue;
    }
    final index = text.indexOf(word.text, cursor);
    if (index < 0) {
      continue;
    }
    final end = index + word.text.length;
    if (select(word)) {
      ranges.add(TextRangeOf(index, end));
    }
    cursor = end;
  }
  return ranges;
}
