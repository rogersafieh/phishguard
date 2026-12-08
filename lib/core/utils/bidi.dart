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

/// Wraps a sentence that is content, not interface (the model's own words),
/// in a first-strong isolate, so that inside an interface-language line such as
/// "Urgency: …" it keeps its own direction and punctuation: a Hebrew sentence
/// in the English interface ends with its full stop on the left, where Hebrew
/// readers expect it (FR-29 rule C.3, Feature 010).
String bidiIsolateContent(String text) => '$_fsi$text$_pdi';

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

/// Left-to-Right Isolate (U+2066): opens an isolate that is always laid out
/// left to right.
final String _lri = String.fromCharCode(0x2066);

/// No-break space (U+00A0): keeps a placeholder's words on one line.
final String _nbsp = String.fromCharCode(0x00A0);

/// A bracketed token such as a redaction placeholder (`[ID number removed]`,
/// `[מספר זהות הוסר]`). It may contain spaces but no bracket, line break or
/// directional control.
final RegExp _bracketToken = RegExp(r'\[[^\[\]\n\u2066-\u2069\u202A-\u202E\u200E\u200F]{1,40}\]');

final RegExp _linkStart = RegExp('https?://', caseSensitive: false);

/// Characters that end a link: whitespace and the directional controls, so
/// an isolate this file opens never contains a control from the message.
final RegExp _linkStop = RegExp(r'[\s\u2066-\u2069\u202A-\u202E\u200E\u200F]');

/// Sentence punctuation that commonly follows a link in prose and is not part
/// of it. A closing square bracket is kept: it may end an attached
/// placeholder.
const String _linkTrailing = '.,;:!?)}>\'"';

/// Presentation only (NFR-14): returns [text] with Unicode isolates added so a
/// link and the redaction placeholders keep a readable order inside a
/// right-to-left paragraph.
///
/// - Each `http(s)://` link, together with any bracketed placeholder attached
///   to it, is wrapped in a left-to-right isolate (LRI … PDI). The link then
///   reads left to right, scheme first, with a removed path or query shown
///   where it was, at the link's end.
/// - Each bracketed placeholder is wrapped in a first-strong isolate
///   (FSI … PDI), so it stays one unit in its own language's direction, and
///   its spaces are shown as no-break spaces, so a line never ends inside it.
///
/// The result is for a read-only `Text` only. It MUST NOT be stored, sent,
/// compared or put in an editable field: the evidence is [text], unchanged.
/// Removing the four isolate controls (U+2066 to U+2069) from the result and
/// turning its no-break spaces back into spaces gives back [text] exactly,
/// when [text] had no isolate controls or no-break spaces of its own.
String isolateForDisplay(String text) {
  if (text.isEmpty) {
    return text;
  }
  final out = StringBuffer();
  var pos = 0;
  for (final link in _linkSpans(text)) {
    out
      ..write(_isolateTokens(text.substring(pos, link.$1)))
      ..write(_lri)
      ..write(_isolateTokens(text.substring(link.$1, link.$2)))
      ..write(_pdi);
    pos = link.$2;
  }
  out.write(_isolateTokens(text.substring(pos)));
  return out.toString();
}

/// The `[start, end)` ranges of the links in [text], each extended over the
/// placeholders attached to it.
List<(int, int)> _linkSpans(String text) {
  final spans = <(int, int)>[];
  var from = 0;
  while (from < text.length) {
    final start = _firstLinkStart(text, from);
    if (start == null) {
      break;
    }
    var end = start.end;
    while (end < text.length) {
      final c = text[end];
      if (c == '[') {
        final token = _bracketToken.matchAsPrefix(text, end);
        if (token == null) {
          break;
        }
        end = token.end;
        continue;
      }
      if (_linkStop.hasMatch(c)) {
        break;
      }
      end++;
    }
    while (end > start.end && _linkTrailing.contains(text[end - 1])) {
      end--;
    }
    spans.add((start.start, end));
    from = end;
  }
  return spans;
}

Match? _firstLinkStart(String text, int from) {
  for (final m in _linkStart.allMatches(text, from)) {
    return m;
  }
  return null;
}

/// Wraps each bracketed token in [segment] in a first-strong isolate, with
/// no-break spaces in place of its spaces.
String _isolateTokens(String segment) => segment.replaceAllMapped(
      _bracketToken,
      (m) => '$_fsi${m[0]!.replaceAll(' ', _nbsp)}$_pdi',
    );
