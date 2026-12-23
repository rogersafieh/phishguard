// Feature 014 (FR-32), T006: the trusted contact is kept, and deleted, on
// the phone.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/help/trusted_contact_store.dart';
import 'package:phishguard/domain/help/trusted_contact.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('nothing stored reads as none', () async {
    final store = TrustedContactStore(await SharedPreferences.getInstance());
    expect(store.read(), isNull);
  });

  test('writes, reads back and deletes', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = TrustedContactStore(prefs);
    await store.write(const TrustedContact(name: 'דנה', phone: '0501234567'));

    final read = store.read();
    expect(read?.name, 'דנה');
    expect(read?.phone, '0501234567');
    expect(prefs.getKeys(), {trustedNameKey, trustedPhoneKey});

    await store.delete();
    expect(store.read(), isNull);
    expect(prefs.getKeys(), isEmpty);
  });

  test('an invalid stored value is ignored', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      trustedNameKey: 'דנה',
      trustedPhoneKey: 'not a number',
    });
    final store = TrustedContactStore(await SharedPreferences.getInstance());
    expect(store.read(), isNull);
  });
}
