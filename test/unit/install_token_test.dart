// T110: install-token generation and persistence.
//
// The token is not a credential — it only bounds casual runaway usage and
// correlates a device's own rate-limit window. What matters here is that it is
// random, stable across reads, and regenerated after a reset.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/analysis/install_token.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // UUIDv4: version nibble 4, variant nibble one of 8/9/a/b.
  final uuidV4 = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<InstallTokenStore> store() async =>
      InstallTokenStore(await SharedPreferences.getInstance());

  test('first launch generates a UUIDv4 and persists it', () async {
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString(installTokenKey), isNull);

    final token = await InstallTokenStore(preferences).getOrCreate();

    expect(token, matches(uuidV4));
    expect(preferences.getString(installTokenKey), token);
  });

  test('is long enough for the server auth check (32-128 chars)', () async {
    // server/src/middleware/auth.ts rejects a token outside this range, so a
    // shorter format here would 401 every request.
    final token = await (await store()).getOrCreate();
    expect(token.length, inInclusiveRange(32, 128));
  });

  test('subsequent reads return the identical value (idempotent)', () async {
    final first = await (await store()).getOrCreate();
    final second = await (await store()).getOrCreate();
    final third = await (await store()).getOrCreate();

    expect(second, first);
    expect(third, first);
  });

  test('repeated reads on one store instance are stable', () async {
    final single = await store();
    final a = await single.getOrCreate();
    final b = await single.getOrCreate();
    expect(b, a);
  });

  test('clearing SharedPreferences yields a fresh token', () async {
    final before = await (await store()).getOrCreate();

    final preferences = await SharedPreferences.getInstance();
    await preferences.clear();

    final after = await InstallTokenStore(preferences).getOrCreate();
    expect(after, matches(uuidV4));
    expect(after, isNot(before));
  });

  test('an empty stored value is treated as absent and regenerated', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      installTokenKey: '',
    });
    final token = await (await store()).getOrCreate();
    expect(token, matches(uuidV4));
    expect(token, isNotEmpty);
  });

  test('an existing token is adopted rather than replaced', () async {
    const existing = 'b6f2c1a0-7d3e-4f1b-9a2c-5e8d0f3a1b2c';
    SharedPreferences.setMockInitialValues(<String, Object>{
      installTokenKey: existing,
    });
    expect(await (await store()).getOrCreate(), existing);
  });
}
