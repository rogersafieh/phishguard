// Feature 017 (FR-35): the draft is not stored and not sent by the app.
//
// The only outward paths are the clipboard (the user taps Copy) and the system
// share sheet (the user taps Share). These tests read the source and fail if
// the feature ever gains a network, storage or telemetry path.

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

List<File> _sources(String dir) =>
    Directory(dir)
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();

List<File> _all() => <File>[
  ..._sources('lib/domain/report_draft'),
  ..._sources('lib/features/report_draft'),
];

void main() {
  test('there are source files to check', () {
    expect(_all().length, greaterThanOrEqualTo(3));
  });

  test('no network, storage or telemetry import', () {
    for (final file in _all()) {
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
    for (final file in _all()) {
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

  test('the draft reaches the clipboard in exactly one place', () {
    final uses = _all()
        .map((f) => RegExp(r'Clipboard\.').allMatches(f.readAsStringSync()))
        .expand((m) => m)
        .length;
    expect(uses, 1);
  });

  test('sharing goes only through the existing share channel', () {
    final sharing = _all()
        .where((f) => RegExp(r'shareText\s*\(').hasMatch(f.readAsStringSync()))
        .map((f) => f.path.replaceAll(r'\', '/'))
        .toList();
    expect(sharing, <String>[
      'lib/features/report_draft/report_draft_screen.dart',
    ]);
  });

  test('the domain code imports no Flutter', () {
    for (final file in _sources('lib/domain/report_draft')) {
      expect(
        file.readAsStringSync().contains("import 'package:flutter"),
        isFalse,
        reason: file.path,
      );
    }
  });
}
