// T064: a hostname's character order survives being placed inside a Hebrew
// RTL run. This is a security property, not cosmetics: if an RTL run can
// reorder a hostname's labels, one domain can be made to look like another.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/utils/bidi.dart';

void main() {
  // U+2068 FIRST STRONG ISOLATE / U+2069 POP DIRECTIONAL ISOLATE, built by
  // code point so no directional control character sits in a source literal.
  final fsi = String.fromCharCode(0x2068);
  final pdi = String.fromCharCode(0x2069);

  group('bidiIsolateHost', () {
    test('wraps the host in an FSI … PDI isolate', () {
      final wrapped = bidiIsolateHost('isr-post.co');
      expect(wrapped, '${fsi}isr-post.co$pdi');
    });

    test('preserves the host characters exactly, in order', () {
      const host = 'login.isr-post.co';
      final wrapped = bidiIsolateHost(host);
      expect(wrapped.substring(1, wrapped.length - 1), host);
      expect(wrapped.replaceAll(fsi, '').replaceAll(pdi, ''), host);
    });

    test('keeps label order inside a Hebrew sentence', () {
      final sentence =
          'אמתו את הכתובת ${bidiIsolateHost('secure.bank.example')} לפני פעולה';
      final start = sentence.indexOf(fsi);
      final end = sentence.indexOf(pdi);
      expect(start, greaterThan(-1));
      expect(end, greaterThan(start));
      // The isolate's content is the host verbatim: the Hebrew around it
      // cannot have reordered the labels.
      expect(sentence.substring(start + 1, end), 'secure.bank.example');
    });

    test('isolates a host that itself mixes scripts', () {
      const host = 'bank-xn--4dbrk0ce.example';
      expect(bidiIsolateHost(host), '$fsi$host$pdi');
    });

    test('handles an empty host without emitting a bare control character', () {
      expect(bidiIsolateHost(''), '$fsi$pdi');
    });
  });

  group('isHost', () {
    test('accepts plausible bare hostnames', () {
      expect(isHost('example.com'), isTrue);
      expect(isHost('sub.domain.example.co.il'), isTrue);
      expect(isHost('isr-post.co'), isTrue);
    });

    test('rejects anything carrying a scheme, path, space or @', () {
      expect(isHost('https://example.com'), isFalse);
      expect(isHost('example.com/login'), isFalse);
      expect(isHost('user@example.com'), isFalse);
      expect(isHost('exa mple.com'), isFalse);
      expect(isHost(''), isFalse);
      expect(isHost('nodot'), isFalse);
    });

    test('rejects an over-length host', () {
      expect(isHost('${'a' * 250}.com'), isFalse);
    });
  });
}
