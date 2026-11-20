/// Bidirectional-text helpers for safely rendering hostnames and identifiers
/// inside a right-to-left (Hebrew) layout.
///
/// Pure Dart — no Flutter imports (NFR-14). Wrapping a hostname in an
/// isolate prevents the surrounding RTL run from reordering its characters,
/// which could otherwise make one domain look like another.
library;

/// First Strong Isolate (U+2068) — opens a bidi isolate.
///
/// Built via [String.fromCharCode] so no directional control character
/// appears in a source literal.
final String _fsi = String.fromCharCode(0x2068);

/// Pop Directional Isolate (U+2069) — closes a bidi isolate.
final String _pdi = String.fromCharCode(0x2069);

/// Wraps [host] in a Unicode bidi isolate (FSI … PDI) so its character order
/// is preserved when rendered inside a right-to-left run.
String bidiIsolateHost(String host) => '$_fsi$host$_pdi';

/// Returns whether [value] is a plausible bare hostname: one or more
/// dot-separated labels of letters, digits, and hyphens, with no scheme,
/// path, whitespace, or `@`.
///
/// This is a cheap structural check for display gating only; it does not
/// validate domain registration or resolve anything on the network.
bool isHost(String value) {
  if (value.isEmpty || value.length > 253) {
    return false;
  }
  return _hostPattern.hasMatch(value);
}

final RegExp _hostPattern = RegExp(
  r'^(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+'
  r'[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$',
);
