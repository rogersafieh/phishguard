// Feature 009, T905: finding candidate reference numbers in a text, on the
// device (FR-30-01 to -03; research R5).
//
// Deterministic regular expressions: no AI, no network. A candidate is only
// "found in the text"; nothing here says whether it exists.

import 'package:phishguard/domain/references/reference.dart';

/// Finds candidates of one kind in a text.
abstract interface class ReferenceExtractor {
  /// The candidates in [text], in order of position.
  Iterable<ReferenceCandidate> find(String text);
}

/// Finds numbers with the UPU S10 shape anywhere in a text, without context:
/// two letters, nine digits, two letters. Upper case may be spaced as printed
/// (`RR 123 456 785 IL`); any case is accepted when contiguous. A spaced lower
/// case form is not, because English words around a nine-digit number would
/// match.
final class S10Extractor implements ReferenceExtractor {
  /// Creates the extractor for [organisation].
  const S10Extractor(this.organisation);

  /// The organisation an S10 number is attributed to.
  final OrganisationId organisation;

  static final RegExp _spaced = RegExp(
    r'(?<![A-Za-z0-9])[A-Z]{2}(?: ?\d){9} ?[A-Z]{2}(?![A-Za-z0-9])',
  );
  static final RegExp _contiguous = RegExp(
    r'(?<![A-Za-z0-9])[A-Za-z]{2}\d{9}[A-Za-z]{2}(?![A-Za-z0-9])',
  );

  @override
  Iterable<ReferenceCandidate> find(String text) {
    final found = <ReferenceCandidate>[];
    final matches = [
      ..._spaced.allMatches(text),
      ..._contiguous.allMatches(text),
    ];
    for (final m in matches) {
      if (found.any((c) => m.start < c.end && c.start < m.end)) {
        continue;
      }
      final raw = m[0]!;
      found.add(
        ReferenceCandidate(
          organisation: organisation,
          kind: ReferenceKind.postalItem,
          value: raw.replaceAll(' ', '').toUpperCase(),
          raw: raw,
          start: m.start,
          end: m.end,
          cue: ExtractionCue.s10Shape,
        ),
      );
    }
    found.sort((a, b) => a.start.compareTo(b.start));
    return found;
  }
}

/// Finds a number that follows a cue phrase, in a text that names the
/// organisation.
///
/// Between the cue and the number there may be up to 25 characters with no
/// digit, slash or line break ("מספר", ":", "no."). The number must not touch
/// a letter or digit on either side.
final class ContextExtractor implements ReferenceExtractor {
  /// Creates the extractor.
  ContextExtractor({
    required this.organisation,
    required this.kind,
    required this.cue,
    required String trigger,
    required String value,
    required this.organisationMention,
    this.minDigits = 0,
    this.exclude,
  }) : _pattern = RegExp(
          '(?:$trigger)[^\\d\\n/]{0,25}?(?<![A-Za-z0-9])($value)(?![A-Za-z0-9])',
          caseSensitive: false,
        );

  /// The organisation the number belongs to.
  final OrganisationId organisation;

  /// The kind of reference.
  final ReferenceKind kind;

  /// The cue recorded on each candidate.
  final ExtractionCue cue;

  /// The fewest digits a value must hold.
  final int minDigits;

  /// Rejects a value that only looks like a reference (a phone number, an
  /// amount): given the text, the value's range and its normal form.
  final bool Function(String text, int start, int end, String normal)? exclude;

  /// The organisation must be named somewhere in the text.
  final RegExp organisationMention;

  final RegExp _pattern;

  @override
  Iterable<ReferenceCandidate> find(String text) sync* {
    if (!organisationMention.hasMatch(text)) {
      return;
    }
    for (final m in _pattern.allMatches(text)) {
      final raw = m[1]!;
      final end = m.end;
      final start = end - raw.length;
      final normal = raw.replaceAll(RegExp('[ -]'), '').toUpperCase();
      if (RegExp(r'\d').allMatches(normal).length < minDigits) {
        continue;
      }
      if (exclude?.call(text, start, end, normal) ?? false) {
        continue;
      }
      yield ReferenceCandidate(
        organisation: organisation,
        kind: kind,
        value: normal,
        raw: raw,
        start: start,
        end: end,
        cue: cue,
      );
    }
  }
}

/// Hebrew letters, for word edges.
const String _he = 'א-ת';

/// Up to two Hebrew prefix letters (and, in, as, to, from, that, the).
const String _hePrefix = '(?<![$_he])[ובכלמשה]{0,2}';

/// A fine or report word, Hebrew or English (research R5).
const String kFineTrigger = '$_fineHe|$_fineEn';
const String _fineHe = '$_hePrefix(?:דו"ח|דו״ח|דוח|קנס)(?![$_he])';
const String _fineEn = r'\b(?:fine|ticket|penalty notice|citation)s?\b';

/// A fine number: 5 to 15 digits, single spaces or hyphens allowed between.
const String kFineValue = r'\d(?:[ -]?\d){4,14}';

/// A text that names the police or traffic.
final RegExp kPoliceOrTrafficMention = RegExp(
  'משטר|תנועה|תעבורה|police|traffic',
  caseSensitive: false,
);

/// A tracking phrase, Hebrew or English (research R5).
const String kPostalTrigger = '$_postalHe|$_trackingEn|$_itemEn';
const String _postalHe =
    '$_hePrefix(?:מספר ה?(?:משלוח|מעקב|חבילה|פריט)|קוד ה?מעקב)(?![$_he])';
const String _trackingEn = r'\btracking (?:number|no\.?|code)';
const String _itemEn = r'\b(?:parcel|item|shipment) (?:number|no\.?)';

/// A postal number without the S10 shape: 8 to 30 letters, digits or hyphens.
const String kPostalValue = '[A-Za-z0-9](?:[A-Za-z0-9-]{6,28})[A-Za-z0-9]';

/// A text that names Israel Post.
final RegExp kIsraelPostMention = RegExp(
  'דואר ישראל|חברת הדואר|הדואר(?! האלקטרוני)|Israel Post',
  caseSensitive: false,
);

final RegExp _currency = RegExp(
  r'^\s?(?:₪|ש"ח|ש״ח|שקל|NIS|ILS|shekel)',
  caseSensitive: false,
);
final RegExp _currencyBefore = RegExp(
  r'(?:₪|NIS|ILS)\s?$',
  caseSensitive: false,
);

/// True for a value that is a phone number or an amount rather than a
/// reference: a leading 0 with 9 or 10 digits, a 972 prefix, a `+` before
/// it, or a currency next to it.
bool looksLikePhoneOrAmount(String text, int start, int end, String normal) {
  final digits = normal.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('0') && (digits.length == 9 || digits.length == 10)) {
    return true;
  }
  if (digits.startsWith('972')) {
    return true;
  }
  if (start > 0 && text[start - 1] == '+') {
    return true;
  }
  return _currency.hasMatch(text.substring(end)) ||
      _currencyBefore.hasMatch(text.substring(0, start));
}
