// Feature 008, T811: replace personal details with placeholders, honour the
// user's keep choices, and re-scan the final text (FR-28-04 to -06).

import 'package:phishguard/domain/community/sensitive_info.dart';

/// Builds the placeholder for a removed item, in the interface language.
typedef PlaceholderFor = String Function(SensitiveCategory category);

/// A placeholder token as the sanitiser writes it: square brackets around a
/// short label. Similarity normalisation reads any such token as one symbol
/// (research R2), so the language of the placeholder never matters.
final RegExp placeholderToken = RegExp(r'\[[^\[\]\n]{1,40}\]');

/// The result of sanitising a text.
class SanitisedText {
  /// Creates a result.
  const SanitisedText({
    required this.text,
    required this.removals,
    required this.keepable,
    required this.kept,
  });

  /// The text with removed items replaced by placeholders.
  final String text;

  /// How many items of each category were removed.
  final Map<SensitiveCategory, int> removals;

  /// Every keepable item found, kept or not, in order (for the keep
  /// switches).
  final List<SensitiveMatch> keepable;

  /// The values that were kept.
  final Set<String> kept;

  /// The total number of removed items.
  int get removedCount => removals.values.fold(0, (a, b) => a + b);
}

/// Sanitises texts with a [SensitiveInfoDetector].
class Sanitiser {
  /// Creates a sanitiser.
  const Sanitiser({this.detector = const SensitiveInfoDetector()});

  /// The detector used for both sanitising and the residual scan.
  final SensitiveInfoDetector detector;

  /// Replaces every detected item in [text] with its [placeholder], except a
  /// keepable item whose exact value is in [keep].
  SanitisedText sanitise(
    String text, {
    required PlaceholderFor placeholder,
    Set<String> keep = const <String>{},
  }) {
    final buffer = StringBuffer();
    final removals = <SensitiveCategory, int>{};
    final keepable = <SensitiveMatch>[];
    final kept = <String>{};
    var cursor = 0;
    for (final match in detector.detect(text)) {
      buffer.write(text.substring(cursor, match.start));
      if (match.keepable) {
        keepable.add(match);
      }
      if (match.keepable && keep.contains(match.value)) {
        buffer.write(match.value);
        kept.add(match.value);
      } else {
        // A removed path keeps its leading slash, so the host stays readable
        // as a host: `https://host.example/[path removed]`.
        final label = placeholder(match.category);
        buffer.write(
          match.category == SensitiveCategory.linkPath ? '/$label' : label,
        );
        removals.update(match.category, (n) => n + 1, ifAbsent: () => 1);
      }
      cursor = match.end;
    }
    buffer.write(text.substring(cursor));
    return SanitisedText(
      text: buffer.toString(),
      removals: Map.unmodifiable(removals),
      keepable: List.unmodifiable(keepable),
      kept: Set.unmodifiable(kept),
    );
  }

  /// The items in [text] that are not resolved: every detected item except a
  /// keepable one whose value is in [kept] (FR-28-06).
  List<SensitiveMatch> residualIssues(String text, Set<String> kept) => [
        for (final match in detector.detect(text))
          if (!(match.keepable && kept.contains(match.value))) match,
      ];
}

/// The number of letters and digits in [text] outside placeholders: the
/// content left once personal details are removed (FR-28-14).
int contentLength(String text) => RegExp(r'[\p{L}\p{N}]', unicode: true)
    .allMatches(text.replaceAll(placeholderToken, ' '))
    .length;
