/// Feature 016 (FR-34, PRD Amendment 010): what the FORMAT of a phone number
/// tells, and what it cannot.
///
/// Pure Dart: no Flutter, no network, no storage. The function reads only the
/// characters it is given, against the Israeli numbering plan. It never looks
/// a number up, never decides that a number is a scam, and never decides that
/// one is safe (Constitution IV).
library;

/// The kind of number the format matches.
enum PhoneKind {
  /// An Israeli mobile number: national form `05X-XXXXXXX`.
  israeliMobile,

  /// An Israeli number tied to a place: area codes 02, 03, 04, 08 and 09.
  israeliLandline,

  /// An Israeli non-geographic number: `072` to `079`.
  israeliVirtual,

  /// `1-800`: free for the caller.
  tollFree,

  /// `1-700`: a business line with its own billing rule.
  sharedCost,

  /// `1-900`: a premium-rate line.
  premiumRate,

  /// `*` followed by 2 to 5 digits: a short service number.
  shortServiceNumber,

  /// 3 to 6 digits with no prefix: emergency, company or SMS sender number.
  shortNumber,

  /// A number with a country code other than Israel's.
  international,
}

/// Why a text could not be read as a phone number.
enum PhoneProblem {
  /// Nothing was entered.
  empty,

  /// The text is longer than any phone number.
  tooLong,

  /// The text holds characters a phone number does not.
  invalidCharacters,

  /// The digits do not fit any format the app knows.
  unrecognisedFormat,
}

/// One thing the check says about the number.
///
/// [isLimitation] separates what the format tells ("observation") from what it
/// cannot tell ("limitation"), the same split the link check uses.
class PhoneFinding {
  /// Creates a finding.
  const PhoneFinding(this.code, {this.isLimitation = false});

  /// A stable identifier; the screen maps it to text.
  final String code;

  /// Whether this is something the check cannot know.
  final bool isLimitation;

  @override
  String toString() => 'PhoneFinding($code${isLimitation ? ', limit' : ''})';
}

/// The result of reading one phone number.
class PhoneAnalysis {
  const PhoneAnalysis._({
    this.kind,
    this.problem,
    this.display = '',
    this.countryCode,
    this.findings = const <PhoneFinding>[],
  });

  const PhoneAnalysis._failed(PhoneProblem problem) : this._(problem: problem);

  /// The kind, or `null` when [problem] is set.
  final PhoneKind? kind;

  /// Why nothing could be said, or `null` when [kind] is set.
  final PhoneProblem? problem;

  /// The number in a clean form, digits and separators only.
  final String display;

  /// The country calling code for an international number, else `null`.
  final String? countryCode;

  /// What was observed, then what cannot be known.
  final List<PhoneFinding> findings;

  /// Whether the number was read.
  bool get isRecognised => kind != null;

  /// The observations only.
  Iterable<PhoneFinding> get observations =>
      findings.where((f) => !f.isLimitation);

  /// The limitations only.
  Iterable<PhoneFinding> get limitations =>
      findings.where((f) => f.isLimitation);
}

/// The longest text read: a number with every separator still fits.
const int kMaxPhoneInputLength = 40;

/// The longest number the international plan allows, in digits (E.164).
const int kMaxInternationalDigits = 15;

/// Calling codes the app names. Others are still recognised as foreign.
const Set<String> kNamedCountryCodes = <String>{
  '1', '7', '20', '27', '30', '31', '32', '33', '34', '36', '39', '40', '41',
  '43', '44', '45', '46', '47', '48', '49', '52', '55', '61', '62', '63', '65',
  '66', '81', '82', '86', '90', '91', '92', '212', '234', '351', '353', '357',
  '358', '380', '961', '962', '963', '964', '966', '970', '971', //
};

/// Reads [raw] as a phone number.
PhoneAnalysis analysePhoneNumber(String raw) {
  final text = _stripControls(raw).trim();
  if (text.isEmpty) {
    return const PhoneAnalysis._failed(PhoneProblem.empty);
  }
  if (text.length > kMaxPhoneInputLength) {
    return const PhoneAnalysis._failed(PhoneProblem.tooLong);
  }
  final ascii = _toAsciiDigits(text);

  if (ascii.startsWith('*')) {
    return _shortService(ascii);
  }

  var extraZero = false;
  var cleaned = ascii;
  if (cleaned.contains('(0)')) {
    cleaned = cleaned.replaceAll('(0)', '');
    extraZero = true;
  }
  cleaned = cleaned.replaceAll(RegExp(r'[\s\-.()/]'), '');
  if (!RegExp(r'^\+?\d*$').hasMatch(cleaned)) {
    return const PhoneAnalysis._failed(PhoneProblem.invalidCharacters);
  }

  var digits = cleaned;
  var international = false;
  var writtenWithoutPlus = false;
  if (digits.startsWith('+')) {
    international = true;
    digits = digits.substring(1);
  } else if (digits.startsWith('00')) {
    international = true;
    writtenWithoutPlus = true;
    digits = digits.substring(2);
  } else if (digits.startsWith('972') && digits.length >= 11) {
    international = true;
    writtenWithoutPlus = true;
  }
  if (digits.isEmpty) {
    return const PhoneAnalysis._failed(PhoneProblem.unrecognisedFormat);
  }

  if (international) {
    if (digits.startsWith('972')) {
      var national = digits.substring(3);
      if (national.startsWith('0')) {
        extraZero = true;
        national = national.substring(1);
      }
      return _israeli(
        national,
        extra: <String>[
          if (extraZero) 'extra-zero',
          if (writtenWithoutPlus) 'no-plus',
        ],
      );
    }
    return _foreign(digits, writtenWithoutPlus: writtenWithoutPlus);
  }

  // A national form: a leading 0 is Israel's trunk prefix.
  if (digits.startsWith('0')) {
    return _israeli(
      digits.substring(1),
      extra: <String>[if (extraZero) 'extra-zero'],
    );
  }
  if (digits.startsWith('1') && digits.length == 10) {
    return _service(digits);
  }
  if (digits.length >= 3 && digits.length <= 6) {
    return _result(PhoneKind.shortNumber, digits, 'short-number');
  }
  return const PhoneAnalysis._failed(PhoneProblem.unrecognisedFormat);
}

PhoneAnalysis _shortService(String ascii) {
  final body = ascii.substring(1).replaceAll(RegExp(r'[\s\-]'), '');
  if (!RegExp(r'^\d{2,5}$').hasMatch(body)) {
    return const PhoneAnalysis._failed(PhoneProblem.invalidCharacters);
  }
  return _result(PhoneKind.shortServiceNumber, '*$body', 'short-service');
}

PhoneAnalysis _israeli(String national, {List<String> extra = const []}) {
  if (national.length == 9 && national.startsWith('5')) {
    final display = '0${national.substring(0, 2)}-${national.substring(2)}';
    return _result(PhoneKind.israeliMobile, display, 'mobile', extra: extra);
  }
  if (national.length == 9 &&
      national.startsWith('7') &&
      '23456789'.contains(national[1])) {
    final display = '0${national.substring(0, 2)}-${national.substring(2)}';
    return _result(PhoneKind.israeliVirtual, display, 'virtual', extra: extra);
  }
  if (national.length == 8 && '23489'.contains(national[0])) {
    final display = '0${national.substring(0, 1)}-${national.substring(1)}';
    return _result(
      PhoneKind.israeliLandline,
      display,
      'landline',
      extra: extra,
    );
  }
  return const PhoneAnalysis._failed(PhoneProblem.unrecognisedFormat);
}

PhoneAnalysis _service(String digits) {
  final display =
      '${digits.substring(0, 1)}-${digits.substring(1, 4)}-'
      '${digits.substring(4, 7)}-${digits.substring(7)}';
  switch (digits.substring(0, 4)) {
    case '1800':
      return _result(PhoneKind.tollFree, display, 'toll-free');
    case '1700':
      return _result(PhoneKind.sharedCost, display, 'shared-cost');
    case '1900':
      return _result(PhoneKind.premiumRate, display, 'premium');
  }
  return const PhoneAnalysis._failed(PhoneProblem.unrecognisedFormat);
}

PhoneAnalysis _foreign(String digits, {required bool writtenWithoutPlus}) {
  if (digits.length < 7 || digits.length > kMaxInternationalDigits) {
    return const PhoneAnalysis._failed(PhoneProblem.unrecognisedFormat);
  }
  String? code;
  for (final length in <int>[3, 2, 1]) {
    if (digits.length > length &&
        kNamedCountryCodes.contains(digits.substring(0, length))) {
      code = digits.substring(0, length);
      break;
    }
  }
  return _result(
    PhoneKind.international,
    '+$digits',
    'international',
    countryCode: code,
    extra: <String>[if (writtenWithoutPlus) 'no-plus'],
  );
}

PhoneAnalysis _result(
  PhoneKind kind,
  String display,
  String kindCode, {
  String? countryCode,
  List<String> extra = const <String>[],
}) {
  return PhoneAnalysis._(
    kind: kind,
    display: display,
    countryCode: countryCode,
    findings: <PhoneFinding>[
      PhoneFinding(kindCode),
      for (final code in extra) PhoneFinding(code),
      // What a format can never tell, always last.
      const PhoneFinding('spoofing', isLimitation: true),
      const PhoneFinding('format-only', isLimitation: true),
    ],
  );
}

/// Removes zero-width and bidirectional control characters, which a copied
/// number often carries and which are not digits.
String _stripControls(String value) => value.replaceAll(
  RegExp('[\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]'),
  '',
);

/// Maps Arabic-Indic (U+0660..U+0669) and Eastern Arabic-Indic
/// (U+06F0..U+06F9) digits to ASCII, so a number typed on an Arabic keyboard
/// reads the same as one typed on a Hebrew or English one.
String _toAsciiDigits(String value) {
  final out = StringBuffer();
  for (final rune in value.runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      out.writeCharCode(0x30 + rune - 0x0660);
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      out.writeCharCode(0x30 + rune - 0x06F0);
    } else {
      out.writeCharCode(rune);
    }
  }
  return out.toString();
}
