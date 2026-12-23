// Feature 014, FR-32 (PRD Amendment 009): keeps the trusted contact on the
// phone, in the app's private preferences. Nothing else is written.

import 'package:phishguard/domain/help/trusted_contact.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preference key for the trusted contact's name.
const String trustedNameKey = 'help.trustedName';

/// Preference key for the trusted contact's phone number.
const String trustedPhoneKey = 'help.trustedPhone';

/// Reads, writes and deletes the trusted contact.
class TrustedContactStore {
  /// Creates a store over [_preferences].
  const TrustedContactStore(this._preferences);

  final SharedPreferences _preferences;

  /// The stored contact, or `null` when there is none or what is stored is
  /// not valid (an old or tampered value is ignored rather than shown).
  TrustedContact? read() {
    final name = _preferences.getString(trustedNameKey);
    final phone = _preferences.getString(trustedPhoneKey);
    if (name == null || phone == null) {
      return null;
    }
    return TrustedContact.tryCreate(name, phone);
  }

  /// Stores [contact], replacing any earlier one.
  Future<void> write(TrustedContact contact) async {
    await _preferences.setString(trustedNameKey, contact.name);
    await _preferences.setString(trustedPhoneKey, contact.phone);
  }

  /// Deletes the stored contact.
  Future<void> delete() async {
    await _preferences.remove(trustedNameKey);
    await _preferences.remove(trustedPhoneKey);
  }
}
