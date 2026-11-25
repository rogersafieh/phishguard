// T540, AC-05-3: link extraction from pasted text, and the request body.
//
// Owner requirement (2026-11-25): user-derived paths, parameters, tokens and
// message contents cannot reach FR-25. On the client that holds by
// construction — the request takes a `Hostname`, which only normalisation
// produces — and this test sweeps realistic messages to prove the body
// carries nothing else.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/intel/hostname/extract.dart';
import 'package:phishguard/domain/intel/hostname/hostname.dart';
import 'package:phishguard/domain/intel/hostname/whatwg_host_parser.dart';
import 'package:phishguard/domain/intel/intel_check_request.dart';

/// A stand-in for ada on the host, adequate for ASCII links only.
class _AsciiParser implements WhatwgHostParser {
  @override
  WhatwgHost? parse(String absoluteUrl) {
    final uri = Uri.tryParse(absoluteUrl);
    if (uri == null || uri.host.isEmpty) return null;
    final isIp = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(uri.host);
    return WhatwgHost(
      hostname: uri.host.toLowerCase(),
      type: isIp ? WhatwgHostType.ipv4 : WhatwgHostType.domain,
    );
  }
}

void main() {
  final parser = _AsciiParser();

  group('extractLinkCandidates', () {
    test('finds links in Hebrew prose and strips wrapping punctuation', () {
      const text =
          'החבילה שלך ממתינה, לתשלום היכנסו ל־(https://pay.example.com/x?id=9). '
          'או בקרו ב־www.example.co.il, תודה!';
      expect(extractLinkCandidates(text), [
        'https://pay.example.com/x?id=9',
        'www.example.co.il',
      ]);
    });

    test('finds scheme-less hosts with paths, and dangerous schemes', () {
      expect(extractLinkCandidates('go to bank.example.com/login now'), [
        'bank.example.com/login',
      ]);
      expect(extractLinkCandidates('click javascript:alert(1)'), [
        'javascript:alert(1)',
      ]);
    });

    test('ignores e-mail addresses, times and plain words', () {
      expect(
        extractLinkCandidates(
          'write to a@b.example.com at 10:30. Note: thanks.',
        ),
        isEmpty,
      );
    });

    test('no link → nothing to send', () {
      expect(extractLinks('שלום, מה שלומך?', parser), isEmpty);
    });
  });

  group('extractLinks', () {
    test('one entry per distinct hostname; uncheckable links are kept', () {
      final links = extractLinks(
        'https://a.example.com/1 https://A.example.com/2 '
        'javascript:void(0) https://192.0.2.1/x',
        parser,
      );
      expect(links.length, 3);
      expect(links[0].result, isA<HostnameFound>());
      expect(links[1].result, isA<HostnameUnsupportedScheme>());
      expect(links[2].result, isA<HostnameIpLiteral>());
    });
  });

  group('the request body carries the hostname and nothing else', () {
    const messages = [
      'לאיפוס הסיסמה: https://login.example.com/reset?token=8f3a91c2e4&user=dana',
      'Your code 482913: https://verify.example.com/otp/482913#auto',
      'https://dana:hunter2@portal.example.com:8443/inbox?session=abc123',
      'Pay the fee at pay.example.co.il/fees?ref=IL-77-2231 today',
      'משלוח 7788 ממתין: http://track.example.net/p/7788?phone=0501234567',
    ];
    const secrets = [
      'token',
      '8f3a91c2e4',
      'dana',
      'hunter2',
      '482913',
      'otp',
      'reset',
      '8443',
      'inbox',
      'session',
      'abc123',
      'fees',
      'IL-77',
      '7788',
      '0501234567',
      'phone',
      'ממתין',
      'משלוח',
      'Pay',
      'code',
    ];

    test(
      'for every realistic message, no path, query, token or text leaks',
      () {
        var bodies = 0;
        for (final message in messages) {
          for (final link in extractLinks(message, parser)) {
            final result = link.result;
            if (result is! HostnameFound) continue;
            final body = jsonEncode(
              IntelCheckRequest(
                requestId: '3f0e1d2c-4b5a-4c6d-8e7f-0123456789ab',
                hostname: result.hostname,
                clientVersion: '1.0.0',
              ).toJson(),
            );
            bodies++;
            for (final secret in secrets) {
              expect(
                body.contains(secret),
                isFalse,
                reason: '"$secret" in $body',
              );
            }
            expect(body, isNot(contains('/')));
            expect(body, isNot(contains('?')));
            expect(body, isNot(contains('#')));
            expect(body, isNot(contains('@')));
          }
        }
        expect(bodies, messages.length);
      },
    );

    test('has exactly three keys', () {
      final found =
          extractLinks('https://example.com/a', parser).single.result
              as HostnameFound;
      final json = IntelCheckRequest(
        requestId: 'r',
        hostname: found.hostname,
        clientVersion: '1.0.0',
      ).toJson();
      expect(json.keys, ['requestId', 'hostname', 'clientVersion']);
      expect(json['hostname'], 'example.com');
    });
  });
}
