/// Pure URL extraction for suspicious-content inspection.
///
/// No Flutter imports, no network access. Extracted URLs are returned as
/// parsed [Uri]s for structural inspection only — callers MUST NOT open them,
/// follow redirects, resolve them, or query any reputation service
/// (FR-005, NFR-13).
library;

/// Matches `http`/`https` URLs by their scheme prefix. Deliberately strict:
/// bare hostnames without a scheme are NOT matched, so ordinary domain-like
/// words in prose are not treated as links.
final RegExp _urlPattern = RegExp(
  r'''https?://[^\s<>"']+''',
  caseSensitive: false,
);

/// Trailing characters commonly adjacent to a URL in prose that are not part
/// of it (sentence punctuation, closing brackets).
const String _trailingTrim = '.,;:!?)]}>\'"';

/// Extracts `http`/`https` URLs from [text].
///
/// Returns parsed [Uri]s with duplicates removed, preserving first-seen
/// order. Entries that fail to parse are skipped. The result is for
/// structural display and flagging only — never for navigation.
List<Uri> extractUrls(String text) {
  final seen = <String>{};
  final result = <Uri>[];
  for (final match in _urlPattern.allMatches(text)) {
    var raw = match.group(0)!;
    while (raw.isNotEmpty && _trailingTrim.contains(raw[raw.length - 1])) {
      raw = raw.substring(0, raw.length - 1);
    }
    if (raw.isEmpty || !seen.add(raw)) {
      continue;
    }
    final uri = Uri.tryParse(raw);
    if (uri != null && uri.hasScheme && uri.host.isNotEmpty) {
      result.add(uri);
    }
  }
  return result;
}

/// Returns the lowercase host of [uri] with no scheme and no path, matching
/// the `UrlFinding.host` shape in `data-model.md` (§1.6).
String hostOf(Uri uri) => uri.host.toLowerCase();
