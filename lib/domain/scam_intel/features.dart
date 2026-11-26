/// Feature 006 (FR-26): bounded, safe feature extraction.
///
/// Pure and linear in the input. Two pipelines are kept APART on purpose:
///
/// * NATURAL-LANGUAGE text (phrases, lexicons, amounts, language detection) is
///   matched on the normalised copy (normalise.dart).
/// * IDENTIFIERS (hostnames, phone numbers) are taken from the ORIGINAL text.
///   Hostnames go to the Feature 005 link extraction and the standards-based
///   host parser UNMODIFIED, with no folding of ours in front of them. Phone
///   numbers get only digit-system, space and dash folding; an invisible or
///   bidirectional character INSIDE an identifier is kept, so it breaks the
///   identifier instead of being silently removed. Natural-language folding
///   can therefore never turn two distinct hostnames or numbers into a false
///   exact match.
library;

import 'package:phishguard/domain/intel/hostname/extract.dart';
import 'package:phishguard/domain/intel/hostname/hostname.dart';
import 'package:phishguard/domain/intel/hostname/whatwg_host_parser.dart';
import 'package:phishguard/domain/scam_intel/normalise.dart';
import 'package:phishguard/domain/scam_intel/types.dart';

/// Most link candidates and most phone candidates examined per message.
const int maxCandidates = 64;

/// The longest token examined by the link, phone and amount extractors. The
/// Feature 005 link-candidate patterns are quadratic in a token's length, so a
/// token is clamped first (a hostname is at most 253 characters, and a URL's
/// host comes first, so nothing a check can use is lost).
const int maxTokenLength = 1024;

/// The fewest letters of a script for it to count as present.
const int minLettersForLanguage = 3;

/// What was found in one message. Internal and transient: it holds hostnames
/// and numbers derived from the message, so it is never part of a result.
final class MessageFeatures {
  /// Creates the features.
  const MessageFeatures({
    required this.hostnames,
    required this.linkCandidates,
    required this.hostParserAvailable,
    required this.phones,
    required this.hasAmount,
    required this.languages,
    required this.linkCandidatesTruncated,
    required this.phoneRunsTruncated,
    required this.tokensClamped,
  });

  /// Canonical hostnames of the links found (de-duplicated).
  final Set<String> hostnames;

  /// How many link candidates there were (parseable or not).
  final int linkCandidates;

  /// Whether a host parser was available for them.
  final bool hostParserAvailable;

  /// Canonical E.164 numbers found.
  final Set<String> phones;

  /// Whether a currency amount appears.
  final bool hasAmount;

  /// The detection languages present.
  final Set<DetectionLanguage> languages;

  /// More link candidates existed than [maxCandidates].
  final bool linkCandidatesTruncated;

  /// More phone-number runs existed than [maxCandidates].
  final bool phoneRunsTruncated;

  /// An over-long token was clamped, so its tail was not examined.
  final bool tokensClamped;

  /// Whether any hostname was found.
  bool get hasLink => hostnames.isNotEmpty;
}

/// Extracts the features of a message. [original] is the bounded original text
/// (identifiers come from it); [normalised] is its normalised copy (natural
/// language comes from it).
MessageFeatures extractFeatures(
  String original,
  String normalised,
  WhatwgHostParser? parser,
) {
  final (clamped, clampedAny) = _clampOriginal(original);
  // One more than the bound, so "exactly the bound" is not reported as cut.
  final all = extractLinkCandidates(clamped).take(maxCandidates + 1).toList();
  final linkTruncated = all.length > maxCandidates;
  final candidates = all.take(maxCandidates).toList();
  final hostnames = <String>{};
  // The letters of a link are not message language: remove the candidates
  // before deciding which languages are present.
  var prose = clamped;
  for (final c in candidates) {
    final result = normaliseLink(c, parser);
    if (result is HostnameFound) {
      hostnames.add(result.hostname.value);
    }
    prose = prose.replaceFirst(c, ' ');
  }
  final (phones, phoneTruncated) = extractPhoneNumbers(
    foldIdentifierDigits(clamped),
  );
  return MessageFeatures(
    hostnames: hostnames,
    linkCandidates: candidates.length,
    hostParserAvailable: parser != null,
    phones: phones,
    hasAmount: _hasAmount(_clampNormalised(normalised)),
    languages: _languages(normaliseForMatching(prose)),
    linkCandidatesTruncated: linkTruncated,
    phoneRunsTruncated: phoneTruncated,
    tokensClamped: clampedAny,
  );
}

final RegExp _longToken = RegExp('\\S{${maxTokenLength + 1},}');

/// Clamps every whitespace-delimited token of the ORIGINAL text to
/// [maxTokenLength], never splitting a surrogate pair. Reports whether any
/// token was clamped.
(String, bool) _clampOriginal(String text) {
  if (text.length <= maxTokenLength) return (text, false);
  var any = false;
  final out = text.replaceAllMapped(_longToken, (m) {
    any = true;
    final token = m[0]!;
    var end = maxTokenLength;
    final last = token.codeUnitAt(end - 1);
    if (last >= 0xD800 && last <= 0xDBFF) {
      end -= 1;
    }
    return token.substring(0, end);
  });
  return (out, any);
}

// The normalised text has single spaces; clamp its tokens the same way for the
// amount pattern (the clamp of the original is what is reported).
String _clampNormalised(String text) {
  if (text.length <= maxTokenLength) return text;
  return text
      .split(' ')
      .map(
        (t) => t.length > maxTokenLength ? t.substring(0, maxTokenLength) : t,
      )
      .join(' ');
}

/// Folds ONLY what an identifier needs: other digit systems to ASCII digits,
/// compatibility spaces to a space and dash variants to a hyphen. Nothing is
/// removed, so an invisible or bidirectional character inside a number stays
/// and breaks it (conservative: an exact artefact never matches through one).
String foldIdentifierDigits(String text) {
  final out = StringBuffer();
  for (final cp in text.runes) {
    if (cp < 0x80) {
      out.writeCharCode(cp);
    } else if (cp >= 0x0660 && cp <= 0x0669) {
      out.writeCharCode(0x30 + cp - 0x0660);
    } else if (cp >= 0x06F0 && cp <= 0x06F9) {
      out.writeCharCode(0x30 + cp - 0x06F0);
    } else if (cp >= 0xFF10 && cp <= 0xFF19) {
      out.writeCharCode(0x30 + cp - 0xFF10);
    } else if (cp == 0xA0 ||
        cp == 0x1680 ||
        (cp >= 0x2000 && cp <= 0x200A) ||
        cp == 0x202F ||
        cp == 0x205F ||
        cp == 0x3000) {
      out.writeCharCode(0x20);
    } else if ((cp >= 0x2010 && cp <= 0x2015) || cp == 0x2212) {
      out.writeCharCode(0x2D);
    } else {
      out.writeCharCode(cp);
    }
  }
  return out.toString();
}

final RegExp _phoneRun = RegExp(r'\+?\(?\d[\d\-. ()]*\d');

/// Finds phone numbers in identifier text (see [foldIdentifierDigits]) and
/// returns them as E.164.
///
/// Handles the Israeli forms (national `0` prefix, `+972`, `972`, a `(0)`
/// after the country code, and grouping with spaces, dashes or dots) and, for
/// a number that starts with `+`, any other country. A digit run that is not a
/// whole valid number (including a valid-looking number embedded in a longer
/// digit sequence) yields nothing. Short codes and `1-700` style numbers are
/// not extracted (documented limit).
Set<String> extractPhones(String identifierText) =>
    extractPhoneNumbers(identifierText).$1;

/// Like [extractPhones], and reports whether more runs existed than
/// [maxCandidates] (the rest were not examined).
(Set<String>, bool) extractPhoneNumbers(String identifierText) {
  final found = <String>{};
  var runs = 0;
  var truncated = false;
  for (final m in _phoneRun.allMatches(identifierText)) {
    if (++runs > maxCandidates) {
      truncated = true;
      break;
    }
    final run = m.group(0)!;
    final plus = run.startsWith('+');
    final tokens = run.split(' ').where((t) => t.isNotEmpty).toList();
    var i = 0;
    while (i < tokens.length) {
      var matched = false;
      final maxJ = tokens.length < i + 5 ? tokens.length : i + 5;
      for (var j = maxJ; j > i; j--) {
        final digits = tokens
            .sublist(i, j)
            .join()
            .replaceAll(RegExp(r'\D'), '');
        final e164 = _canonicalPhone(digits, plus && i == 0);
        if (e164 != null) {
          found.add(e164);
          i = j;
          matched = true;
          break;
        }
      }
      if (!matched) i += 1;
    }
  }
  return (found, truncated);
}

bool _validIsraeliNsn(String nsn) =>
    (nsn.length == 8 && '23489'.contains(nsn[0])) ||
    (nsn.length == 9 && (nsn[0] == '5' || nsn[0] == '7'));

String? _canonicalPhone(String digits, bool plus) {
  if (digits.length < 8 || digits.length > 15) return null;
  if (digits.startsWith('972')) {
    var nsn = digits.substring(3);
    if (nsn.startsWith('0')) nsn = nsn.substring(1);
    return _validIsraeliNsn(nsn) ? '+972$nsn' : null;
  }
  if (plus) {
    return digits.startsWith('0') ? null : '+$digits';
  }
  if (digits.startsWith('0')) {
    final nsn = digits.substring(1);
    return _validIsraeliNsn(nsn) ? '+972$nsn' : null;
  }
  return null;
}

// Currency words are matched in normalised text: quotes are already folded, so
// the abbreviation ש"ח carries an ASCII quote.
const String _currency =
    '(?:\u20AA|\u05E9"\u05D7|\u05E9\u05D7|\u05E9\u05E7\u05DC\u05D9\u05DD|'
    '\u05E9\u05E7\u05DC|nis|ils|\u0634\u064A\u0643\u0644|'
    '\u0634\u064A\u0643\u0644\u0627\u062A|\u0634\u0648\u0627\u0643\u0644)';
final RegExp _amountAfter = RegExp(
  '\\d[\\d,.]* ?$_currency(?![\\p{L}])',
  unicode: true,
);
final RegExp _amountBefore = RegExp('$_currency ?\\d', unicode: true);

bool _hasAmount(String text) =>
    _amountAfter.hasMatch(text) || _amountBefore.hasMatch(text);

Set<DetectionLanguage> _languages(String text) {
  var he = 0;
  var ar = 0;
  var en = 0;
  for (final cp in text.runes) {
    if (cp >= 0x05D0 && cp <= 0x05EA) {
      he += 1;
    } else if ((cp >= 0x0621 && cp <= 0x064A) ||
        (cp >= 0x0671 && cp <= 0x06D3)) {
      ar += 1;
    } else if (cp >= 0x61 && cp <= 0x7A) {
      en += 1;
    }
  }
  return {
    if (he >= minLettersForLanguage) DetectionLanguage.hebrew,
    if (ar >= minLettersForLanguage) DetectionLanguage.arabic,
    if (en >= minLettersForLanguage) DetectionLanguage.english,
  };
}

final RegExp _wordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Whether [phrase] occurs in [text] at word boundaries: the characters on
/// either side (if any) are not letters or digits. Both are normalised.
bool containsPhrase(String text, String phrase) =>
    indexOfPhrase(text, phrase, 0) >= 0;

/// The index of the first occurrence of [phrase] in [text] at or after [from]
/// that sits at word boundaries, or -1.
int indexOfPhrase(String text, String phrase, int from) {
  if (phrase.isEmpty) return -1;
  var start = from;
  while (true) {
    final at = text.indexOf(phrase, start);
    if (at < 0) return -1;
    final endAt = at + phrase.length;
    final okBefore = at == 0 || !_isWord(_runeBefore(text, at));
    final okAfter = endAt >= text.length || !_isWord(_runeAt(text, endAt));
    if (okBefore && okAfter) return at;
    start = at + 1;
  }
}

/// The longest quoted span that is treated as a quotation (characters).
const int maxQuotedSpan = 300;

/// Returns [text] with every quotation replaced by spaces of the same length.
///
/// A quotation is a span between two double quotes (the normaliser has already
/// folded the curly, angle and Hebrew double quotes into the straight one). The
/// opening quote must not follow a letter or digit and must be followed by a
/// non-space; the closing quote must follow a non-space and not be followed by
/// a letter or digit; so a Hebrew abbreviation mark inside a word never opens a
/// quotation. An unbalanced or over-long quotation is not masked: the text is
/// then examined as written, which can only make a request MORE visible.
String maskQuotedSpans(String text) {
  if (!text.contains('"')) return text;
  final out = StringBuffer();
  var i = 0;
  var copiedTo = 0;
  while (true) {
    final open = text.indexOf('"', i);
    if (open < 0) break;
    i = open + 1;
    final opensOk =
        (open == 0 || !_isWord(_runeBefore(text, open))) &&
        open + 1 < text.length &&
        !_isSpaceUnit(text.codeUnitAt(open + 1));
    if (!opensOk) continue;
    var close = text.indexOf('"', open + 1);
    int? found;
    while (close >= 0 && close - open <= maxQuotedSpan) {
      final closesOk =
          !_isSpaceUnit(text.codeUnitAt(close - 1)) &&
          (close + 1 >= text.length ||
              !_isWord(_runeAt(text, close + 1)));
      if (closesOk) {
        found = close;
        break;
      }
      close = text.indexOf('"', close + 1);
    }
    if (found == null) continue;
    out
      ..write(text.substring(copiedTo, open))
      ..write(' ' * (found - open + 1));
    copiedTo = found + 1;
    i = found + 1;
  }
  out.write(text.substring(copiedTo));
  return out.toString();
}

bool _isSpaceUnit(int unit) =>
    unit == 0x20 || unit == 0x09 || unit == 0x0A || unit == 0x0D;

/// Clause boundaries: a line break, `!`, `?`, `;`, a full stop followed by a
/// space or the end, or one of the contrast words but, however, and their
/// Hebrew and Arabic equivalents. A comma does not end a clause, and neither
/// does a colon: "a reminder: we will never ask you to send the code" is one
/// clause, so the negation reaches the request.
final RegExp _clauseBreak = RegExp(
  r'[\n\r!?;]+|\.(?=\s|$)|(?<![\p{L}\p{N}])(?:but|however|\u05D0\u05D1\u05DC|\u05D0\u05D5\u05DC\u05DD|\u0644\u0643\u0646|\u0648\u0644\u0643\u0646)(?![\p{L}\p{N}])',
  unicode: true,
);

/// Splits [masked] into clause spans (start, end), skipping blank clauses.
List<(int, int)> splitClauses(String masked) {
  final spans = <(int, int)>[];
  var start = 0;
  for (final m in _clauseBreak.allMatches(masked)) {
    if (m.start > start) spans.add((start, m.start));
    start = m.end;
  }
  if (start < masked.length) spans.add((start, masked.length));
  return [
    for (final s in spans)
      if (masked.substring(s.$1, s.$2).trim().isNotEmpty) s,
  ];
}

bool _isWord(int rune) => _wordChar.hasMatch(String.fromCharCode(rune));

int _runeAt(String text, int i) {
  final hi = text.codeUnitAt(i);
  if (hi >= 0xD800 && hi <= 0xDBFF && i + 1 < text.length) {
    final lo = text.codeUnitAt(i + 1);
    if (lo >= 0xDC00 && lo <= 0xDFFF) {
      return 0x10000 + ((hi - 0xD800) << 10) + (lo - 0xDC00);
    }
  }
  return hi;
}

int _runeBefore(String text, int i) {
  final lo = text.codeUnitAt(i - 1);
  if (lo >= 0xDC00 && lo <= 0xDFFF && i >= 2) {
    final hi = text.codeUnitAt(i - 2);
    if (hi >= 0xD800 && hi <= 0xDBFF) {
      return 0x10000 + ((hi - 0xD800) << 10) + (lo - 0xDC00);
    }
  }
  return lo;
}
