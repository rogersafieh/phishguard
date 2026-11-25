// T540: the Dart-side rules of FR-25 hostname normalisation, on the host.
//
// The WHATWG parsing itself (ada) runs only on Android and is asserted
// against every vector there (integration_test/intel_hostname_vectors_test).
// Here a fake parser isolates what THIS code decides: the scheme, the
// absolute URL handed to the parser, IP classification, the trailing-dot and
// length rules, and the explicit refusal when no parser is available.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/intel/hostname/hostname.dart';
import 'package:phishguard/domain/intel/hostname/whatwg_host_parser.dart';

/// Records what it was asked, and answers with a configured host.
class _FakeParser implements WhatwgHostParser {
  _FakeParser([this.answer]);

  WhatwgHost? answer;
  final List<String> calls = [];

  @override
  WhatwgHost? parse(String absoluteUrl) {
    calls.add(absoluteUrl);
    return answer;
  }
}

WhatwgHost _domain(String host) =>
    WhatwgHost(hostname: host, type: WhatwgHostType.domain);

Map<String, dynamic> _contract() => jsonDecode(
  File('specs/005-threat-intelligence/contracts/hostname-vectors.v2.json')
      .readAsStringSync(),
) as Map<String, dynamic>;

void main() {
  group('scheme decisions (contract client rule 2)', () {
    test('every unsupported_scheme vector is refused before parsing', () {
      final vectors = (_contract()['clientVectors'] as List)
          .cast<Map<String, dynamic>>()
          .where(
            (v) => (v['client'] as Map)['outcome'] == 'unsupported_scheme',
          );
      expect(vectors, isNotEmpty);
      for (final vector in vectors) {
        final parser = _FakeParser();
        final result = normaliseLink(vector['input'] as String, parser);
        expect(
          result,
          isA<HostnameUnsupportedScheme>(),
          reason: '${vector['id']}',
        );
        expect(parser.calls, isEmpty, reason: '${vector['id']}');
      }
    });

    test(
      'a scheme-less link is parsed as https; host:port is not a scheme',
      () {
        final parser = _FakeParser(_domain('bank.co.il'));
        normaliseLink('bank.co.il:443/login', parser);
        normaliseLink('example.co.il/path', parser);
        normaliseLink('HTTP://Example.com/', parser);
        expect(parser.calls, [
          'https://bank.co.il:443/login',
          'https://example.co.il/path',
          'HTTP://Example.com/',
        ]);
      },
    );

    test('surrounding C0 controls and spaces are stripped first', () {
      final parser = _FakeParser(_domain('example.com'));
      normaliseLink(' \t https://example.com/ \n', parser);
      expect(parser.calls, ['https://example.com/']);
    });
  });

  group('outcomes', () {
    test('no parser on this device → not processable, nothing parsed', () {
      expect(
        normaliseLink('https://example.com/', null),
        isA<HostnameNotProcessable>(),
      );
    });

    test('the parser rejects the URL → malformed', () {
      expect(
        normaliseLink('https://exa mple.com/', _FakeParser()),
        isA<HostnameMalformed>(),
      );
    });

    test('an IPv4 or IPv6 host → ip literal, never a hostname', () {
      for (final host in [
        const WhatwgHost(hostname: '127.0.0.1', type: WhatwgHostType.ipv4),
        const WhatwgHost(hostname: '[2001:db8::1]', type: WhatwgHostType.ipv6),
        _domain('192.0.2.10'),
      ]) {
        expect(
          normaliseLink('https://x/', _FakeParser(host)),
          isA<HostnameIpLiteral>(),
        );
      }
    });

    test('one trailing dot is removed; two make it malformed', () {
      final one = normaliseLink('x', _FakeParser(_domain('example.com.')));
      expect((one as HostnameFound).hostname.value, 'example.com');
      expect(
        normaliseLink('x', _FakeParser(_domain('example.com..'))),
        isA<HostnameMalformed>(),
      );
    });

    test('label and host length limits are exact: 63 and 253', () {
      final l63 = 'a' * 63;
      final h253 = '$l63.$l63.$l63.${'a' * 57}.com';
      expect(h253.length, 253);
      expect(
        normaliseLink('x', _FakeParser(_domain('$l63.com'))),
        isA<HostnameFound>(),
      );
      expect(
        normaliseLink('x', _FakeParser(_domain('${l63}a.com'))),
        isA<HostnameMalformed>(),
      );
      expect(
        normaliseLink('x', _FakeParser(_domain(h253))),
        isA<HostnameFound>(),
      );
      expect(
        normaliseLink('x', _FakeParser(_domain('a$h253'))),
        isA<HostnameMalformed>(),
      );
    });

    test('an empty label is malformed', () {
      expect(
        normaliseLink('x', _FakeParser(_domain('a..example.com'))),
        isA<HostnameMalformed>(),
      );
    });

    test('every subdomain is kept; nothing is reduced', () {
      final r = normaliseLink('x', _FakeParser(_domain('a.b.c.example.com')));
      expect((r as HostnameFound).hostname.value, 'a.b.c.example.com');
    });

    test('an A-label host is marked internationalised', () {
      final r = normaliseLink('x', _FakeParser(_domain('xn--5dbedt4e.co.il')));
      expect((r as HostnameFound).hostname.isInternationalised, isTrue);
    });

    test('a Hostname never prints its value (FR-25.10)', () {
      final r = normaliseLink('x', _FakeParser(_domain('dana-cohen.example')));
      final hostname = (r as HostnameFound).hostname;
      expect(hostname.value, 'dana-cohen.example');
      expect('$hostname', isNot(contains('dana')));
      expect(hostname.toString(), 'Hostname(<redacted>)');
    });
  });
}
