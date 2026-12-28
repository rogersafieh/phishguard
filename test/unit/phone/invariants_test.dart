// Feature 016 (FR-34): the phone number never leaves the phone.
//
// The check is pure Dart over a string. These tests read the source and fail
// if the feature ever imports a network, storage or telemetry package, or logs.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const List<String> _forbiddenImports = <String>[
  'dart:io',
  'dart:html',
  'package:http',
  'package:dio',
  'package:web_socket',
  'package:url_launcher',
  'package:shared_preferences',
  'package:sqflite',
  'package:drift',
  'package:path_provider',
  'package:flutter_secure_storage',
  'package:hive',
  'package:firebase',
  'package:sentry',
  'dart:developer',
];

final List<RegExp> _logging = <RegExp>[
  RegExp(r'\bprint\s*\('),
  RegExp(r'\bdebugPrint\s*\('),
  RegExp(r'\blog\s*\('),
];

List<File> _sources() => <String>['lib/domain/phone', 'lib/features/phone']
    .expand(
      (dir) =>
          Directory(dir)
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart')),
    )
    .toList();

void main() {
  test('there are source files to check', () {
    expect(_sources().length, greaterThanOrEqualTo(3));
  });

  test('no network, storage or telemetry import', () {
    for (final file in _sources()) {
      final text = file.readAsStringSync();
      for (final prefix in _forbiddenImports) {
        expect(
          RegExp("import\\s+['\"]${RegExp.escape(prefix)}").hasMatch(text),
          isFalse,
          reason: '${file.path} imports $prefix',
        );
      }
    }
  });

  test('nothing is printed or logged', () {
    for (final file in _sources()) {
      final text = file.readAsStringSync();
      for (final pattern in _logging) {
        expect(
          pattern.hasMatch(text),
          isFalse,
          reason: '${file.path} matches $pattern',
        );
      }
    }
  });

  test('the domain code imports no Flutter', () {
    for (final file in Directory(
      'lib/domain/phone',
    ).listSync().whereType<File>()) {
      expect(
        file.readAsStringSync().contains("import 'package:flutter"),
        isFalse,
        reason: file.path,
      );
    }
  });
}
