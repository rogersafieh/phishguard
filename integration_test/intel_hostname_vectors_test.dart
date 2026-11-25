// T540, AC-05-4: the client half of the shared hostname contract, run against
// the REAL ada parser (libphishguard_url.so) on an Android device or emulator.
//
// Every client vector in hostname-vectors.v2.json — Unicode, IDNA, Punycode,
// deceptive authority boundaries, IP literals, schemes, length limits — must
// produce the recorded outcome and hostname. The server half runs in Node
// (server/test/intel/hostname.test.ts) and workerd
// (server/test-workers/intel.spec.ts).
//
// Run: flutter test integration_test/intel_hostname_vectors_test.dart -d <device>

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:phishguard/data/intel/ada_host_parser.dart';
import 'package:phishguard/domain/intel/hostname/hostname.dart';

import 'intel/hostname_vectors_embedded.dart';

String _outcomeOf(HostnameResult result) => switch (result) {
  HostnameFound() => 'hostname',
  HostnameMalformed() => 'malformed',
  HostnameUnsupportedScheme() => 'unsupported_scheme',
  HostnameIpLiteral() => 'ip_literal',
  HostnameNotProcessable() => 'not_processable',
};

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final contract = jsonDecode(hostnameVectorsJson) as Map<String, dynamic>;
  final vectors = (contract['clientVectors'] as List)
      .cast<Map<String, dynamic>>();

  testWidgets('the ada library loads on this device', (tester) async {
    expect(AdaHostParser.tryLoad(), isNotNull);
  });

  testWidgets('every client vector matches the contract under ada', (
    tester,
  ) async {
    final parser = AdaHostParser.tryLoad();
    expect(parser, isNotNull);
    expect(contract['referenceAdaVersion'], '3.4.4');
    expect(vectors.length, greaterThan(60));

    final mismatches = <String>[];
    for (final vector in vectors) {
      final id = vector['id'] as String;
      final expected = vector['client'] as Map<String, dynamic>;
      final result = normaliseLink(vector['input'] as String, parser);
      final outcome = _outcomeOf(result);
      if (outcome != expected['outcome']) {
        mismatches.add(
          '$id: outcome $outcome, contract ${expected['outcome']}',
        );
        continue;
      }
      if (result is HostnameFound &&
          result.hostname.value != expected['hostname']) {
        mismatches.add(
          '$id: hostname ${result.hostname.value}, '
          'contract ${expected['hostname']}',
        );
      }
    }
    expect(mismatches, isEmpty);
  });

  testWidgets(
    'the device ada gives the reference ada answer on every IDNA vector, '
    'including the known disagreements with tr46',
    (tester) async {
      final parser = AdaHostParser.tryLoad()!;
      final idna = (contract['idnaReferenceVectors'] as List)
          .cast<Map<String, dynamic>>();
      expect(idna.length, greaterThanOrEqualTo(30));
      final mismatches = <String>[];
      for (final vector in idna) {
        final host = parser.parse('https://${vector['domain']}/')?.hostname;
        if (host != vector['ada']) {
          mismatches.add('${vector['id']}: device $host, ada ${vector['ada']}');
        }
      }
      expect(mismatches, isEmpty);
    },
  );

  testWidgets('hostile inputs fail closed at the FFI boundary', (tester) async {
    final parser = AdaHostParser.tryLoad()!;
    // Embedded NULs travel inside the length-delimited buffer.
    expect(parser.parse('https://exa\u0000mple.com/'), isNull);
    // A lone surrogate is encoded as U+FFFD, which no host may contain.
    expect(parser.parse('https://ex\uD800ample.com/'), isNull);
    // A very long input is parsed or refused without crashing.
    final long = 'https://${'a' * 70}.example.com/${'p' * 200000}';
    expect(parser.parse(long)?.hostname, '${'a' * 70}.example.com');
    // Only ASCII hostnames come back across the boundary.
    expect(
      parser.parse('https://בדיקה.co.il/')?.hostname,
      'xn--5dbedt4e.co.il',
    );
  });

  testWidgets('parsing many links does not leak or crash', (tester) async {
    final parser = AdaHostParser.tryLoad()!;
    for (var i = 0; i < 5000; i++) {
      expect(
        parser.parse('https://host-$i.example.com/p?q=$i')?.hostname,
        'host-$i.example.com',
      );
    }
  });
}
