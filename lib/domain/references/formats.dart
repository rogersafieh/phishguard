// Feature 009, T904: format checks, only where a published source documents
// the format (FR-30-05 to -08; research R2, R3).
//
// The only documented format is UPU S10. No length, prefix or checksum is
// assumed for any other reference: those get [NoDocumentedFormat].

/// A published standard a format check follows.
final class FormatStandard {
  /// Creates a standard record.
  const FormatStandard({
    required this.id,
    required this.title,
    required this.source,
  });

  /// A short identifier, such as `UPU-S10`.
  final String id;

  /// The standard's title.
  final String title;

  /// Where the format is documented, and what the project read.
  final String source;
}

/// UPU standard S10 (research R2).
const FormatStandard kUpuS10 = FormatStandard(
  id: 'UPU-S10',
  title: 'UPU S10: identification of postal items, 13-character identifier',
  source: 'Universal Postal Union standard S10 (S10-12; the UPU catalogue '
      'lists S10-13). Read: en.wikipedia.org "S10 (UPU standard)", '
      'revision 1373861781, 2026-12-08. The UPU PDF itself was not read.',
);

/// Why a number does not match its documented format.
enum FormatMismatchReason {
  /// The check digit does not fit the serial number.
  checkDigit,
}

/// The result of a format check.
sealed class FormatResult {
  const FormatResult();
}

/// Well formed by the documented [standard], check digit included. Says
/// nothing about whether the number exists.
final class FormatMatches extends FormatResult {
  /// Creates the result.
  const FormatMatches(this.standard);

  /// The standard checked against.
  final FormatStandard standard;
}

/// Not well formed by the documented [standard]: possibly a typing error.
/// Not by itself a sign of fraud.
final class FormatMismatch extends FormatResult {
  /// Creates the result.
  const FormatMismatch(this.standard, this.reason);

  /// The standard checked against.
  final FormatStandard standard;

  /// What did not fit.
  final FormatMismatchReason reason;
}

/// No documented format is known for this reference; nothing was checked.
final class NoDocumentedFormat extends FormatResult {
  /// Creates the result.
  const NoDocumentedFormat();
}

/// The S10 shape, in normal form: two letters, eight digits, a check digit,
/// two letters.
final RegExp s10NormalForm = RegExp(r'^[A-Z]{2}\d{9}[A-Z]{2}$');

const List<int> _s10Weights = <int>[8, 6, 4, 2, 3, 5, 9, 7];

/// The UPU S10 check digit for an eight-digit [serial], as documented:
/// weights 8 6 4 2 3 5 9 7, C = 11 - (S mod 11), 10 becomes 0, 11 becomes 5.
int s10CheckDigit(String serial) {
  if (!RegExp(r'^\d{8}$').hasMatch(serial)) {
    throw ArgumentError.value(serial, 'serial', 'eight digits');
  }
  var sum = 0;
  for (var i = 0; i < 8; i++) {
    sum += (serial.codeUnitAt(i) - 0x30) * _s10Weights[i];
  }
  final c = 11 - (sum % 11);
  return switch (c) {
    10 => 0,
    11 => 5,
    _ => c,
  };
}

/// Checks a normal-form [value] against UPU S10. A value without the S10
/// shape has no documented format to check against.
FormatResult checkS10(String value) {
  if (!s10NormalForm.hasMatch(value)) {
    return const NoDocumentedFormat();
  }
  final serial = value.substring(2, 10);
  final check = value.codeUnitAt(10) - 0x30;
  return s10CheckDigit(serial) == check
      ? const FormatMatches(kUpuS10)
      : const FormatMismatch(kUpuS10, FormatMismatchReason.checkDigit);
}
