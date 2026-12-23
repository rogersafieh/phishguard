/// FR-32 (PRD Amendment 009): the one person the user chose to keep at hand.
///
/// Holds only a name and a phone number the user typed on purpose. Pure Dart.
library;

/// The longest name kept.
const int kTrustedNameMaxLength = 40;

/// A person the user trusts, to call before acting on a message.
class TrustedContact {
  /// Creates a contact. Use [TrustedContact.tryCreate] for user input.
  const TrustedContact({required this.name, required this.phone});

  /// The name, trimmed, 1 to [kTrustedNameMaxLength] characters.
  final String name;

  /// The phone number, normalised: digits, with a leading `+` for `+972`.
  final String phone;

  /// A contact from what the user typed, or `null` when either part is not
  /// valid. See [isValidName] and [normalizePhone].
  static TrustedContact? tryCreate(String name, String phone) {
    final trimmed = name.trim();
    final normalized = normalizePhone(phone);
    if (!isValidName(trimmed) || normalized == null) {
      return null;
    }
    return TrustedContact(name: trimmed, phone: normalized);
  }
}

/// Whether [name] (already trimmed) is a name we keep.
bool isValidName(String name) =>
    name.isNotEmpty && name.length <= kTrustedNameMaxLength;

/// The Israeli phone number in [input] with spaces, dashes, dots and brackets
/// removed, or `null` when it is not one.
///
/// Accepted: a local number starting with 0 (9 or 10 digits, such as
/// 0501234567 or 031234567), or the same in international form, `+972`
/// followed by 8 or 9 digits without the leading 0.
String? normalizePhone(String input) {
  final compact = input.replaceAll(RegExp(r'[\s\-.()]'), '');
  if (RegExp(r'^0[1-9]\d{7,8}$').hasMatch(compact)) {
    return compact;
  }
  if (RegExp(r'^\+972[1-9]\d{7,8}$').hasMatch(compact)) {
    return compact;
  }
  return null;
}
