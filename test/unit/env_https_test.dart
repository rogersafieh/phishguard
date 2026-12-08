// Feature 010, T1020: Constitution III (HTTPS only) is enforced by the app
// itself, because Dart's HTTP client does not consult Android's network
// security config: a release build given an http:// address was shown, on the
// emulator, to send the message in plain text.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/env/env.dart';

void main() {
  group('a release build', () {
    bool allowed(String value) => Env.isAllowedBaseUrl(value, release: true);

    test('accepts https only', () {
      expect(allowed('https://phishguard-proxy.example.workers.dev'), isTrue);
      expect(allowed('https://proxy.example:8443/base'), isTrue);
    });

    test('refuses plain HTTP to any host, loopback included', () {
      for (final value in <String>[
        'http://127.0.0.1:8787',
        'http://localhost:8787',
        'http://10.0.2.2:8787',
        'http://phishguard-proxy.example.workers.dev',
        'HTTP://proxy.example',
      ]) {
        expect(allowed(value), isFalse, reason: value);
      }
    });
  });

  group('a development build (debug, profile)', () {
    bool allowed(String value) => Env.isAllowedBaseUrl(value, release: false);

    test('accepts https, and http to loopback and the emulator alias', () {
      expect(allowed('https://proxy.example'), isTrue);
      expect(allowed('http://127.0.0.1:8787'), isTrue);
      expect(allowed('http://localhost:8787'), isTrue);
      expect(allowed('http://10.0.2.2:8787'), isTrue);
    });

    test('refuses plain HTTP to anything else, a LAN address included', () {
      for (final value in <String>[
        'http://192.168.1.20:8787',
        'http://proxy.example',
        'http://127.0.0.1.nip.io:8787',
        'http://[::1]:8787',
      ]) {
        expect(allowed(value), isFalse, reason: value);
      }
    });
  });

  test('no build accepts an empty, hostless or credentialed address', () {
    for (final release in <bool>[true, false]) {
      for (final value in <String>[
        '',
        '   ',
        'proxy.example',
        'https://',
        'https://user:secret@proxy.example',
        'http://user@127.0.0.1:8787',
        'ftp://proxy.example',
        'file:///etc/hosts',
      ]) {
        expect(
          Env.isAllowedBaseUrl(value, release: release),
          isFalse,
          reason: '$value (release: $release)',
        );
      }
    }
  });
}
