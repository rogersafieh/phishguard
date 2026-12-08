// Dense checks: one per line is easier to review than wrapped.
// ignore_for_file: lines_longer_than_80_chars

// Feature 010, T1012 and T1014: the Android configuration a beta depends on.
//  - The release manifest requests INTERNET and nothing else, and keeps app
//    data out of cloud backup and device transfer.
//  - Plain HTTP is allowed only in development builds (debug, profile), and
//    only to loopback and the emulator's host alias; release has no exception.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String read(String path) => File(path).readAsStringSync();

void main() {
  const main = 'android/app/src/main';

  test('the release manifest requests INTERNET and no other permission', () {
    final manifest = read('$main/AndroidManifest.xml');
    final permissions = RegExp(r'<uses-permission\s+android:name="([^"]+)"').allMatches(manifest).map((m) => m[1]).toList();
    expect(permissions, ['android.permission.INTERNET']);
  });

  test('app data never leaves the device by backup or device transfer', () {
    final manifest = read('$main/AndroidManifest.xml');
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:fullBackupContent="false"'));
    expect(manifest, contains('android:dataExtractionRules="@xml/data_extraction_rules"'));
    final rules = read('$main/res/xml/data_extraction_rules.xml');
    for (final section in ['cloud-backup', 'device-transfer']) {
      final body = RegExp('<$section>(.*?)</$section>', dotAll: true).firstMatch(rules)![1]!;
      for (final domain in ['root', 'file', 'database', 'sharedpref', 'external']) {
        expect(body, contains('<exclude domain="$domain" />'), reason: '$section $domain');
      }
      expect(body, isNot(contains('<include')));
    }
  });

  test('release has no cleartext exception at all', () {
    expect(read('$main/AndroidManifest.xml'), isNot(contains('usesCleartextTraffic')));
    expect(read('$main/AndroidManifest.xml'), isNot(contains('networkSecurityConfig')));
    expect(File('$main/res/xml/network_security_config.xml').existsSync(), isFalse);
  });

  test('development builds allow plain HTTP to loopback and the emulator alias only', () {
    final debug = read('android/app/src/debug/res/xml/network_security_config.xml');
    final profile = read('android/app/src/profile/res/xml/network_security_config.xml');
    expect(profile, debug);
    expect(debug, contains('<base-config cleartextTrafficPermitted="false" />'));
    final domains = RegExp('<domain includeSubdomains="false">([^<]+)</domain>').allMatches(debug).map((m) => m[1]).toList();
    expect(domains, ['10.0.2.2', '127.0.0.1', 'localhost']);
    expect(debug, isNot(contains('includeSubdomains="true"')));
    for (final manifest in ['android/app/src/debug/AndroidManifest.xml', 'android/app/src/profile/AndroidManifest.xml']) {
      expect(read(manifest), contains('android:networkSecurityConfig="@xml/network_security_config"'), reason: manifest);
    }
  });
}
