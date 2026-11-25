/// Finds link candidates in pasted text, on the device (Feature 005, FR-25.2).
///
/// The candidates are only *candidates*: each one is then normalised by
/// `normaliseLink`, and only a resulting `Hostname` can ever be sent. The
/// pasted text itself never leaves the device on this path.
///
/// Independent of FR-24's client code (D9, option B): FR-24 sends text to the
/// server and extracts links there; nothing here is shared with it.
library;

import 'package:phishguard/domain/intel/hostname/hostname.dart';
import 'package:phishguard/domain/intel/hostname/whatwg_host_parser.dart';

// Characters that commonly wrap a link in prose, and are not part of it.
const String _leadingWrap = '([{<"\'«„“‘';
const String _trailingPunctuation = '.,;:!?"\'»”’';
const Map<String, String> _closers = {')': '(', ']': '[', '}': '{', '>': '<'};
// Hebrew prefix letters (ל, ב, מ, ו, ש, ה, כ) attach to a word with a maqaf.
const String _maqaf = '־';

final RegExp _hasSchemeSeparator = RegExp('://');
final RegExp _schemeStart = RegExp(r'[a-zA-Z][a-zA-Z0-9+.\-]*://');
final RegExp _dangerousScheme = RegExp(
  r'^(javascript|data|vbscript|file|intent):\S',
  caseSensitive: false,
);
// A scheme-less host: a label, a dot, and a letter-only top label, optionally
// followed by a port and a path. Unicode letters are allowed (IDN hosts).
final RegExp _bareHost = RegExp(
  r'^[\p{L}\p{N}][\p{L}\p{N}\-.]*\.\p{L}{2,}\.?(:\d{1,5})?([/?#].*)?$',
  unicode: true,
);
final RegExp _bareIpv4 = RegExp(
  r'^\d{1,3}(\.\d{1,3}){3}(:\d{1,5})?([/?#].*)?$',
);
final RegExp _whitespace = RegExp(r'\s+', unicode: true);

/// Returns the link candidates in [text], in order of appearance.
List<String> extractLinkCandidates(String text) {
  final candidates = <String>[];
  for (final token in text.split(_whitespace)) {
    final candidate = _unwrap(token);
    if (candidate.isEmpty) continue;
    if (_hasSchemeSeparator.hasMatch(candidate) ||
        _dangerousScheme.hasMatch(candidate) ||
        _bareHost.hasMatch(candidate) ||
        _bareIpv4.hasMatch(candidate)) {
      candidates.add(candidate);
    }
  }
  return candidates;
}

String _unwrap(String token) {
  // Start the candidate where the link starts: at a `scheme://`, at `www.`,
  // or after a Hebrew prefix joined by a maqaf ("ל־", "ב־").
  var s = token;
  final scheme = _schemeStart.firstMatch(s);
  final www = s.toLowerCase().indexOf('www.');
  if (scheme != null) {
    s = s.substring(scheme.start);
  } else if (www > 0) {
    s = s.substring(www);
  } else if (s.contains(_maqaf)) {
    s = s.substring(s.lastIndexOf(_maqaf) + 1);
  }

  var start = 0;
  while (start < s.length && _leadingWrap.contains(s[start])) {
    start++;
  }
  s = s.substring(start);

  // Strip trailing punctuation, and a closing bracket only when unbalanced,
  // so `alert(1)` and `/wiki/Foo_(bar)` keep theirs.
  while (s.isNotEmpty) {
    final last = s[s.length - 1];
    final opener = _closers[last];
    if (_trailingPunctuation.contains(last) ||
        (opener != null && _count(s, opener) < _count(s, last))) {
      s = s.substring(0, s.length - 1);
    } else {
      break;
    }
  }
  return s;
}

int _count(String s, String char) => char.allMatches(s).length;

/// One extracted link and what normalisation made of it.
final class ExtractedLink {
  /// Pairs a candidate with its normalisation result.
  const ExtractedLink(this.candidate, this.result);

  /// The candidate as it appeared in the pasted text (stays on the device).
  final String candidate;

  /// What normalisation produced.
  final HostnameResult result;
}

/// Extracts and normalises every link in [text].
///
/// Identical hostnames appear once (the first occurrence is kept), so the user
/// chooses among distinct site names. Links that cannot be checked are kept,
/// so the screen can say why.
List<ExtractedLink> extractLinks(String text, WhatwgHostParser? parser) {
  final seen = <String>{};
  final links = <ExtractedLink>[];
  for (final candidate in extractLinkCandidates(text)) {
    final result = normaliseLink(candidate, parser);
    if (result is HostnameFound && !seen.add(result.hostname.value)) continue;
    links.add(ExtractedLink(candidate, result));
  }
  return links;
}
