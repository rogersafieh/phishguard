// Feature 008, T810: on-device detection of personal details (FR-28-03, -04).
//
// Deterministic: regular expressions, check-digit validators and context
// windows. No AI, no network, no dictionary (research R1). It is a filter, not
// a guarantee: the review screen says so, and no document may claim otherwise
// (constitution, FR-28 clause 2).
//
// A match's `value` is held in memory only, for the review screen; it is never
// serialised, logged or printed (`toString` omits it).

/// The detector's version, recorded in every report's provenance.
const String kDetectorVersion = 'community-pii-1';

/// What kind of personal detail a match is.
enum SensitiveCategory {
  /// An Israeli ID number (teudat zehut). Always removed.
  israeliId(keepable: false),

  /// A payment card number, or "ending in" plus four digits. Always removed.
  paymentCard(keepable: false),

  /// An IBAN or a bank account number. Always removed.
  bankAccount(keepable: false),

  /// A one-time, verification or PIN code. Always removed.
  oneTimeCode(keepable: false),

  /// A name in a personal greeting. Always removed.
  personName(keepable: false),

  /// A vehicle licence plate. Always removed.
  vehiclePlate(keepable: false),

  /// A link's query, fragment or user information. Always removed.
  linkQuery(keepable: false),

  /// A phone number. Removed by default; may be kept as the sender's.
  phone(keepable: true),

  /// An e-mail address. Removed by default; may be kept as the sender's.
  email(keepable: true),

  /// A link's path. Removed by default; may be kept unless it looks personal.
  linkPath(keepable: true);

  SensitiveCategory({required this.keepable});

  /// Whether the user may choose to keep an item of this category.
  final bool keepable;
}

/// One detected personal detail.
class SensitiveMatch {
  /// Creates a match over `text.substring(start, end)`.
  const SensitiveMatch({
    required this.category,
    required this.start,
    required this.end,
    required this.value,
    required this.keepable,
  });

  /// The category.
  final SensitiveCategory category;

  /// Start offset in the scanned text (UTF-16 code units).
  final int start;

  /// End offset (exclusive).
  final int end;

  /// The matched text. Memory only.
  final String value;

  /// Whether this item may be kept: its category allows it and the item
  /// itself passes the per-item rules (research R3).
  final bool keepable;

  @override
  String toString() => 'SensitiveMatch(${category.name}, $start-$end)';
}

/// A link found in a text, split into the parts the detector treats apart.
class LinkSpan {
  /// Creates a link span.
  const LinkSpan({
    required this.start,
    required this.end,
    required this.host,
    required this.userInfo,
    required this.path,
    required this.rest,
  });

  /// Offsets of the whole link.
  final int start;

  /// End offset (exclusive).
  final int end;

  /// The host as written (with any port removed).
  final String host;

  /// `user:pass@` with offsets, or null.
  final ({int start, int end})? userInfo;

  /// The path (from its `/`) with offsets, or null when empty or just `/`.
  final ({int start, int end})? path;

  /// The query and fragment (from `?` or `#`) with offsets, or null.
  final ({int start, int end})? rest;
}

// Top-level domains accepted for a link written without a scheme or `www.`.
// A short list keeps "Mr.Smith" and "12.90" from becoming links. Links with a
// scheme or `www.` are accepted with any domain.
const Set<String> _bareTlds = <String>{
  'com', 'net', 'org', 'info', 'biz', 'co', 'io', 'me', 'app', 'xyz', 'top',
  'site', 'online', 'link', 'live', 'shop', 'club', 'vip', 'cc', 'ly', 'gl',
  'to', 'il', 'uk', 'de', 'ru', 'cn', 'in', 'us', 'eu', 'ws', 'tk', 'ml',
  'ga', 'cf', 'gq', 'icu', 'buzz', 'store', 'click', 'page', 'help',
  // Reserved for documentation and tests (RFC 2606, RFC 6761).
  'example', 'test', 'invalid',
};

// The local part starts with a letter or digit, so a Hebrew prefix and its
// hyphen ("ל-") are not taken into the address.
final RegExp _email = RegExp(
  r'(?<![A-Za-z0-9._%+])[A-Za-z0-9][A-Za-z0-9._%+-]*@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
);

// A link starts with a scheme or `www.`; or is a bare host with a known TLD.
// The body stops at whitespace, quotes, angle brackets and square brackets
// (so a placeholder is never read as part of a path).
final RegExp _schemeLink = RegExp(
  r'''(?:https?://|www\.)[^\s<>"'\[\]]+''',
  caseSensitive: false,
);
final RegExp _bareLink = RegExp(
  r'''(?<![\w@./-])(?:[A-Za-z0-9-]+\.)+([A-Za-z]{2,24})(?::\d{1,5})?(?:[/?#][^\s<>"'\[\]]*)?''',
);
const String _trailingPunctuation = '.,;:!?)]}\'"״׳';

final RegExp _ibanIsraeli = RegExp(r'\bIL\d{2}(?: ?\d){19}\b');
final RegExp _ibanGrouped = RegExp(
  r'\b[A-Z]{2}\d{2}(?: [A-Z0-9]{4}){2,7}(?: [A-Z0-9]{1,4})?\b',
);
final RegExp _ibanCompact = RegExp(r'\b[A-Z]{2}\d{2}[A-Z0-9]{11,30}\b');

final RegExp _cardRun = RegExp(r'(?<!\d)(?:\d[ -]?){12,18}\d(?!\d)');
final RegExp _cardEnding = RegExp(
  r'(?:המסתיים ב|שמסתיים ב|המסתיימת ב|שמסתיימת ב|ending in|ends with|ending with)[-\s:]*(\d{4})(?!\d)',
  caseSensitive: false,
);

final RegExp _idNine = RegExp(r'(?<!\d)\d{9}(?!\d)');
final RegExp _idDashed = RegExp(r'(?<!\d)\d{8}-\d(?!\d)');
final RegExp _idContext = RegExp(
  r'''(?:ת\.ז\.?|ת"ז|ת״ז|תעודת זהות|מספר זהות|מס' זהות|\bID number\b|\bID\b|\bidentity number\b)''',
  caseSensitive: false,
);
// A whole number, not the tail or head of a grouped one such as 050-0000123.
final RegExp _idValue = RegExp(r'(?<!\d)(?<!\d[-.])\d{5,9}(?!\d)(?![-.]\d)');

final List<RegExp> _phones = <RegExp>[
  // Israeli mobile, landline and VoIP, with +972 or a leading 0.
  RegExp(r'(?<![\d+])(?:\+972[-\s]?|0)(?:5\d|7\d|[23489])[-\s]?\d{3}[-\s]?\d{4}(?!\d)'),
  // Toll-free and shared-cost numbers.
  RegExp(r'(?<!\d)1[-\s]?(?:800|700|599|801)[-\s]?\d{2,3}[-\s]?\d{3,4}(?!\d)'),
  // Star numbers.
  RegExp(r'(?<![\w*])\*\d{4}(?!\d)'),
  // Other international numbers.
  RegExp(r'(?<![\d+])\+(?!972)\d{1,3}[-\s]?\(?\d{1,4}\)?(?:[-\s]?\d{2,4}){2,4}(?!\d)'),
];

final RegExp _plateContext = RegExp(
  r'(?:רכב|לוחית|רישוי|\bplate\b|\bvehicle\b|\bcar\b)',
  caseSensitive: false,
);
final RegExp _plateValue = RegExp(
  r'(?<!\d)(?:\d{2,3}-\d{2,3}-\d{2,3}|\d{7,8})(?!\d)',
);

final RegExp _accountContext = RegExp(
  r'''(?:חשבון|ח-ן|ח"ן|ח״ן|סניף|\baccount\b|\bacct\b|\bbranch\b)''',
  caseSensitive: false,
);
final RegExp _accountValue = RegExp(
  r'(?<!\d)(?:\d{2,3}-\d{3}-\d{4,9}|\d{4,13})(?!\d)',
);

final RegExp _codeContext = RegExp(
  r'(?:קוד|סיסמה|סיסמא|\bcode\b|\bOTP\b|\bPIN\b|\bpassword\b|\bpasscode\b)',
  caseSensitive: false,
);
final RegExp _codeValue = RegExp(r'(?<!\d)\d{4,8}(?!\d)');
final RegExp _codeBefore = RegExp(
  r'(?<!\d)(\d{4,8})(?!\d)\s*(?:is your|הוא קוד|זהו קוד|הוא הקוד)',
  caseSensitive: false,
);

// A name token: Hebrew letters (with geresh, gershayim, apostrophe or
// hyphen), or a capitalised Latin word.
const String _nameToken =
    '(?:[א-ת][א-ת\'"׳״-]{1,15}'
    "|[A-Z][A-Za-z'-]{1,15})";
final RegExp _greeting = RegExp(
  r"""(?:^|(?<=[\s,.!:;"'(]))"""
  '(?:שלום|היי|הי|לכבוד|Hi|HI|hi|Hello|hello|Dear|dear|Hey|hey)'
  r'[\s,]+('
  '$_nameToken'
  r')(?:\s+('
  '$_nameToken'
  r'))?(?=\s*(?:[,.!:;\n]|$))',
);
const Set<String> _notNames = <String>{
  'לקוח', 'לקוחה', 'לקוחות', 'יקר', 'יקרה', 'יקרים', 'רב', 'לך', 'לכם', 'לכן',
  'מנוי', 'מנויה', 'משתמש', 'משתמשת', 'נהג', 'נהגת', 'חבר', 'חברה', 'שוב',
  'customer', 'user', 'client', 'sir', 'madam', 'friend', 'there', 'all',
  'team', 'member', 'subscriber', 'again',
};

// How far after a context word a value may start (research R1).
const int _contextWindow = 20;

/// The on-device personal-details detector.
class SensitiveInfoDetector {
  /// Creates the detector. It holds no state.
  const SensitiveInfoDetector();

  /// Finds the personal details in [text], sorted by position and never
  /// overlapping. Detection order sets priority (research R1).
  List<SensitiveMatch> detect(String text) {
    final accepted = <SensitiveMatch>[];
    final reserved = <(int, int)>[];

    bool free(int start, int end) {
      for (final (s, e) in reserved) {
        if (start < e && s < end) {
          return false;
        }
      }
      return true;
    }

    void accept(
      SensitiveCategory category,
      int start,
      int end, {
      bool? keepable,
      bool reserve = true,
    }) {
      if (start >= end || !free(start, end)) {
        return;
      }
      accepted.add(
        SensitiveMatch(
          category: category,
          start: start,
          end: end,
          value: text.substring(start, end),
          keepable: keepable ?? category.keepable,
        ),
      );
      if (reserve) {
        reserved.add((start, end));
      }
    }

    // 1. Links: the whole span is reserved, then its personal parts emitted.
    // A link with a scheme comes first, so `user:pw@host` is a link's user
    // information, not an e-mail address.
    for (final link in findLinks(text)) {
      if (!free(link.start, link.end)) {
        continue;
      }
      final userInfo = link.userInfo;
      if (userInfo != null) {
        accepted.add(
          SensitiveMatch(
            category: SensitiveCategory.linkQuery,
            start: userInfo.start,
            end: userInfo.end,
            value: text.substring(userInfo.start, userInfo.end),
            keepable: false,
          ),
        );
      }
      final path = link.path;
      if (path != null) {
        final value = text.substring(path.start, path.end);
        accepted.add(
          SensitiveMatch(
            category: SensitiveCategory.linkPath,
            start: path.start,
            end: path.end,
            value: value,
            keepable: isKeepableLinkPath(value),
          ),
        );
      }
      final rest = link.rest;
      if (rest != null) {
        accepted.add(
          SensitiveMatch(
            category: SensitiveCategory.linkQuery,
            start: rest.start,
            end: rest.end,
            value: text.substring(rest.start, rest.end),
            keepable: false,
          ),
        );
      }
      reserved.add((link.start, link.end));
    }

    // 2. E-mail addresses outside links.
    for (final m in _email.allMatches(text)) {
      accept(SensitiveCategory.email, m.start, m.end);
    }

    // 3. IBANs.
    for (final pattern in <RegExp>[_ibanIsraeli, _ibanGrouped, _ibanCompact]) {
      for (final m in pattern.allMatches(text)) {
        if (isValidIban(m[0]!)) {
          accept(SensitiveCategory.bankAccount, m.start, m.end);
        }
      }
    }

    // 4. Payment cards.
    for (final m in _cardRun.allMatches(text)) {
      final digits = m[0]!.replaceAll(RegExp('[ -]'), '');
      if (digits.length >= 13 && digits.length <= 19 && isLuhnValid(digits)) {
        accept(SensitiveCategory.paymentCard, m.start, m.end);
      }
    }
    for (final m in _cardEnding.allMatches(text)) {
      final groupStart = m.start + m[0]!.length - m[1]!.length;
      accept(SensitiveCategory.paymentCard, groupStart, m.end);
    }

    // 5. Israeli ID numbers: valid check digit, or any 5-9 digits after an
    // ID word.
    for (final m in _idNine.allMatches(text)) {
      if (isValidIsraeliId(m[0]!)) {
        accept(SensitiveCategory.israeliId, m.start, m.end);
      }
    }
    for (final m in _idDashed.allMatches(text)) {
      if (isValidIsraeliId(m[0]!.replaceAll('-', ''))) {
        accept(SensitiveCategory.israeliId, m.start, m.end);
      }
    }
    for (final (start, end)
        in _afterContext(text, _idContext, _idValue, free)) {
      accept(SensitiveCategory.israeliId, start, end);
    }

    // 6. Phone numbers.
    for (final pattern in _phones) {
      for (final m in pattern.allMatches(text)) {
        accept(SensitiveCategory.phone, m.start, m.end);
      }
    }

    // 7. Vehicle plates, 8. bank accounts, 9. codes: context-dependent.
    for (final (start, end)
        in _afterContext(text, _plateContext, _plateValue, free)) {
      accept(SensitiveCategory.vehiclePlate, start, end);
    }
    for (final (start, end)
        in _afterContext(text, _accountContext, _accountValue, free)) {
      accept(SensitiveCategory.bankAccount, start, end);
    }
    for (final (start, end)
        in _afterContext(text, _codeContext, _codeValue, free)) {
      accept(SensitiveCategory.oneTimeCode, start, end);
    }
    for (final m in _codeBefore.allMatches(text)) {
      final start = m.start;
      accept(SensitiveCategory.oneTimeCode, start, start + m[1]!.length);
    }

    // 10. Names in a personal greeting.
    for (final m in _greeting.allMatches(text)) {
      final first = m[1]!;
      if (_notNames.contains(first.toLowerCase())) {
        continue;
      }
      final firstStart = m.start + m[0]!.indexOf(first);
      var end = firstStart + first.length;
      final second = m[2];
      if (second != null && !_notNames.contains(second.toLowerCase())) {
        end = m.start + m[0]!.lastIndexOf(second) + second.length;
      }
      accept(SensitiveCategory.personName, firstStart, end);
    }

    accepted.sort((a, b) => a.start.compareTo(b.start));
    return accepted;
  }
}

/// Finds the links in [text]: scheme or `www.` links, and bare hosts with a
/// known top-level domain (e-mail addresses are not links).
List<LinkSpan> findLinks(String text) {
  final spans = <LinkSpan>[];
  final taken = <(int, int)>[];

  bool overlaps(int start, int end) =>
      taken.any((t) => start < t.$2 && t.$1 < end);

  void add(int start, int rawEnd) {
    var end = rawEnd;
    while (end > start && _trailingPunctuation.contains(text[end - 1])) {
      end--;
    }
    if (end <= start || overlaps(start, end)) {
      return;
    }
    final span = _split(text, start, end);
    if (span != null) {
      spans.add(span);
      taken.add((start, end));
    }
  }

  for (final m in _schemeLink.allMatches(text)) {
    add(m.start, m.end);
  }
  // An e-mail address is not a bare link to its domain.
  for (final m in _email.allMatches(text)) {
    if (!overlaps(m.start, m.end)) {
      taken.add((m.start, m.end));
    }
  }
  for (final m in _bareLink.allMatches(text)) {
    if (_bareTlds.contains(m[1]!.toLowerCase())) {
      add(m.start, m.end);
    }
  }
  spans.sort((a, b) => a.start.compareTo(b.start));
  return spans;
}

LinkSpan? _split(String text, int start, int end) {
  final link = text.substring(start, end);
  var authorityStart = 0;
  final scheme = RegExp('^https?://', caseSensitive: false).firstMatch(link);
  if (scheme != null) {
    authorityStart = scheme.end;
  }
  var authorityEnd = link.length;
  for (var i = authorityStart; i < link.length; i++) {
    final c = link[i];
    if (c == '/' || c == '?' || c == '#') {
      authorityEnd = i;
      break;
    }
  }
  final authority = link.substring(authorityStart, authorityEnd);
  if (authority.isEmpty) {
    return null;
  }
  ({int start, int end})? userInfo;
  var hostPart = authority;
  final at = authority.lastIndexOf('@');
  if (at >= 0) {
    userInfo = (
      start: start + authorityStart,
      end: start + authorityStart + at + 1,
    );
    hostPart = authority.substring(at + 1);
  }
  final colon = hostPart.lastIndexOf(':');
  final host = colon > 0 ? hostPart.substring(0, colon) : hostPart;
  if (host.isEmpty || !host.contains('.')) {
    return null;
  }

  var pathEnd = link.length;
  for (var i = authorityEnd; i < link.length; i++) {
    if (link[i] == '?' || link[i] == '#') {
      pathEnd = i;
      break;
    }
  }
  final pathText = link.substring(authorityEnd, pathEnd);
  final path = pathText.isEmpty || pathText == '/'
      ? null
      : (start: start + authorityEnd, end: start + pathEnd);
  final rest = pathEnd < link.length
      ? (start: start + pathEnd, end: end)
      : null;
  return LinkSpan(
    start: start,
    end: end,
    host: host,
    userInfo: userInfo,
    path: path,
    rest: rest,
  );
}

/// Whether a link [path] may be kept: no run of 5 or more digits and no
/// token-like segment (16 or more characters mixing letters and digits).
bool isKeepableLinkPath(String path) {
  if (RegExp(r'\d{5,}').hasMatch(path)) {
    return false;
  }
  for (final segment in path.split(RegExp('[/._-]'))) {
    if (segment.length >= 16 &&
        RegExp('[A-Za-z]').hasMatch(segment) &&
        RegExp(r'\d').hasMatch(segment)) {
      return false;
    }
  }
  return true;
}

/// Whether [digits] (5 to 9 digits) is a valid Israeli ID number.
///
/// The number is padded on the left to 9 digits. Each digit is multiplied by
/// 1 or 2 alternately, the digits of each product are summed, and the total
/// must be divisible by 10.
bool isValidIsraeliId(String digits) {
  if (!RegExp(r'^\d{5,9}$').hasMatch(digits)) {
    return false;
  }
  final padded = digits.padLeft(9, '0');
  if (padded == '000000000') {
    return false;
  }
  var sum = 0;
  for (var i = 0; i < 9; i++) {
    var product = (padded.codeUnitAt(i) - 48) * (i.isEven ? 1 : 2);
    if (product > 9) {
      product -= 9;
    }
    sum += product;
  }
  return sum % 10 == 0;
}

/// Whether [digits] passes the Luhn check.
bool isLuhnValid(String digits) {
  if (!RegExp(r'^\d+$').hasMatch(digits)) {
    return false;
  }
  var sum = 0;
  var double = false;
  for (var i = digits.length - 1; i >= 0; i--) {
    var d = digits.codeUnitAt(i) - 48;
    if (double) {
      d *= 2;
      if (d > 9) {
        d -= 9;
      }
    }
    sum += d;
    double = !double;
  }
  return sum % 10 == 0;
}

/// Whether [value] is a valid IBAN (ISO 13616 mod 97). Spaces are ignored.
bool isValidIban(String value) {
  final iban = value.replaceAll(' ', '').toUpperCase();
  if (!RegExp(r'^[A-Z]{2}\d{2}[A-Z0-9]{11,30}$').hasMatch(iban)) {
    return false;
  }
  if (iban.startsWith('IL') && iban.length != 23) {
    return false;
  }
  final rearranged = iban.substring(4) + iban.substring(0, 4);
  var remainder = 0;
  for (final unit in rearranged.codeUnits) {
    final part = unit >= 65 ? '${unit - 55}' : String.fromCharCode(unit);
    for (final c in part.codeUnits) {
      remainder = (remainder * 10 + (c - 48)) % 97;
    }
  }
  return remainder == 1;
}

/// The value spans that start within [_contextWindow] characters after a
/// [context] match.
///
/// A context word inside an already reserved span (a link's query, such as
/// `?id=556`) is not context: [free] says whether a span is still free.
Iterable<(int, int)> _afterContext(
  String text,
  RegExp context,
  RegExp value,
  bool Function(int start, int end) free,
) sync* {
  for (final c in context.allMatches(text)) {
    if (!free(c.start, c.end)) {
      continue;
    }
    final windowEnd = (c.end + _contextWindow + 16).clamp(0, text.length);
    final slice = text.substring(c.end, windowEnd);
    final m = value.firstMatch(slice);
    if (m != null && m.start <= _contextWindow) {
      yield (c.end + m.start, c.end + m.end);
    }
  }
}
