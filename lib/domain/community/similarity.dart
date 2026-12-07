// Feature 008, T814: normalisation, fingerprints and text similarity for
// duplicates and campaigns (FR-28-12, -13; research R4).
//
// The thresholds are development values set on the synthetic set, not
// calibrated claims.

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:phishguard/domain/community/report.dart';
import 'package:phishguard/domain/community/sanitiser.dart';
import 'package:phishguard/domain/community/sensitive_info.dart';

/// Similarity at or above which two reports are near duplicates.
const double kNearDuplicateThreshold = 0.8;

/// Similarity at or above which two reports join one campaign.
const double kCampaignThreshold = 0.5;

final RegExp _hebrewPoints = RegExp('[֑-ׇ]');
final RegExp _punctuation = RegExp(r'[\p{P}\p{S}]', unicode: true);
final RegExp _digits = RegExp(r'\d+');
final RegExp _spaces = RegExp(r'\s+');

/// Normalises a sanitised report text for comparison:
/// 1. each link becomes its host;
/// 2. each placeholder becomes `§`;
/// 3. each run of digits becomes `#`;
/// 4. Hebrew points, punctuation and symbols are removed;
/// 5. Latin letters are lowercased and whitespace is collapsed.
String normaliseForComparison(String text) {
  final links = findLinks(text);
  final buffer = StringBuffer();
  var cursor = 0;
  for (final link in links) {
    buffer
      ..write(text.substring(cursor, link.start))
      ..write(' ${normaliseHost(link.host)} ');
    cursor = link.end;
  }
  buffer.write(text.substring(cursor));
  return buffer
      .toString()
      .replaceAll(placeholderToken, ' § ')
      .replaceAll(_digits, '#')
      .replaceAll(_hebrewPoints, '')
      .replaceAllMapped(
        _punctuation,
        (m) => m[0] == '#' || m[0] == '§' ? m[0]! : ' ',
      )
      .toLowerCase()
      .replaceAll(_spaces, ' ')
      .trim();
}

/// A comparable digest of a report text.
class TextFingerprint {
  /// Builds the fingerprint of [text].
  factory TextFingerprint.of(String text) {
    final normalised = normaliseForComparison(text);
    final tokens =
        normalised.isEmpty ? const <String>[] : normalised.split(' ');
    final shingles = <String>{
      if (tokens.length < 3)
        ...tokens
      else
        for (var i = 0; i + 1 < tokens.length; i++)
          '${tokens[i]} ${tokens[i + 1]}',
    };
    return TextFingerprint._(
      sha256.convert(utf8.encode(normalised)).toString(),
      Set.unmodifiable(shingles),
    );
  }

  const TextFingerprint._(this.exact, this.shingles);

  /// SHA-256 of the normalised text: equal for exact duplicates.
  final String exact;

  /// Word bigrams (or single words for very short texts).
  final Set<String> shingles;

  /// Jaccard similarity of the two shingle sets, in [0, 1].
  double similarity(TextFingerprint other) {
    if (exact == other.exact) {
      return 1;
    }
    if (shingles.isEmpty || other.shingles.isEmpty) {
      return 0;
    }
    final intersection = shingles.intersection(other.shingles).length;
    final union = shingles.length + other.shingles.length - intersection;
    return intersection / union;
  }
}
