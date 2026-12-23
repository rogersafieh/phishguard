/// FR-32 (PRD Amendment 009): the help screen's providers.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/data/help/dialer.dart';
import 'package:phishguard/data/help/trusted_contact_store.dart';
import 'package:phishguard/domain/help/trusted_contact.dart';

/// Opens the dialler. Tests override it with a fake.
final Provider<Dialer> dialerProvider = Provider<Dialer>(
  (ref) => const PlatformDialer(),
);

/// Where the trusted contact is kept, or `null` where nothing should persist.
///
/// `main()` overrides it with a store over the device's preferences. Tests
/// that do not override it keep the contact in memory only.
final Provider<TrustedContactStore?> trustedContactStoreProvider =
    Provider<TrustedContactStore?>((ref) => null);

/// The trusted contact, or `null` when the user has not saved one.
final NotifierProvider<TrustedContactController, TrustedContact?>
trustedContactProvider =
    NotifierProvider<TrustedContactController, TrustedContact?>(
      TrustedContactController.new,
    );

/// Holds the trusted contact and persists changes to it.
class TrustedContactController extends Notifier<TrustedContact?> {
  @override
  TrustedContact? build() => ref.watch(trustedContactStoreProvider)?.read();

  /// Saves [contact], replacing any earlier one.
  Future<void> save(TrustedContact contact) async {
    state = contact;
    await ref.read(trustedContactStoreProvider)?.write(contact);
  }

  /// Deletes the contact from the screen and from the phone.
  Future<void> delete() async {
    state = null;
    await ref.read(trustedContactStoreProvider)?.delete();
  }
}
