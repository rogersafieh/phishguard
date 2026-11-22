// T063: URL extraction is structural only. Nothing here opens, resolves or
// queries anything (FR-005, NFR-13) — these are pure string functions.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/utils/url_extract.dart';

void main() {
  group('extractUrls', () {
    test('extracts a plain http and https URL', () {
      final urls = extractUrls('ראו http://example.com ואת https://b.example');
      expect(urls.map((u) => u.toString()), <String>[
        'http://example.com',
        'https://b.example',
      ]);
    });

    test('extracts a shortened URL with its path intact', () {
      final urls = extractUrls('לחצו כאן https://bit.ly/3xYz9Q עכשיו');
      expect(urls, hasLength(1));
      expect(hostOf(urls.first), 'bit.ly');
      expect(urls.first.path, '/3xYz9Q');
    });

    test('extracts a URL embedded in a Hebrew RTL run without mangling it', () {
      // Mixed-bidi case: the surrounding Hebrew must not affect the parse.
      final urls = extractUrls('דחוף! אמתו בכתובת https://isr-post.co/verify כאן');
      expect(urls, hasLength(1));
      expect(hostOf(urls.first), 'isr-post.co');
      expect(urls.first.path, '/verify');
    });

    test('strips trailing sentence punctuation', () {
      for (final suffix in <String>['.', ',', ';', ':', '!', '?', ')', ']']) {
        final urls = extractUrls('ראו https://example.com$suffix');
        expect(urls.single.toString(), 'https://example.com', reason: suffix);
      }
    });

    test('does NOT extract a bare hostname', () {
      // Ordinary domain-like words in prose are not links.
      expect(extractUrls('example.com הוא אתר'), isEmpty);
      expect(extractUrls('www.example.com'), isEmpty);
    });

    test('does NOT extract a data: or javascript: scheme', () {
      // These are the schemes that would be dangerous if ever rendered as
      // something tappable, so they must never enter the pipeline at all.
      expect(extractUrls('javascript:alert(1)'), isEmpty);
      expect(extractUrls('data:text/html;base64,AAAA'), isEmpty);
      expect(extractUrls('file:///etc/passwd'), isEmpty);
      expect(extractUrls('ftp://example.com'), isEmpty);
    });

    test('de-duplicates while preserving first-seen order', () {
      final urls = extractUrls(
        'https://a.example ואז https://b.example ואז https://a.example',
      );
      expect(urls.map(hostOf), <String>['a.example', 'b.example']);
    });

    test('returns nothing for text without URLs', () {
      expect(extractUrls('אין כאן שום כתובת'), isEmpty);
      expect(extractUrls(''), isEmpty);
    });
  });

  group('hostOf', () {
    test('lowercases the host and drops scheme, path and query', () {
      final uri = Uri.parse('https://Example-ISR-Post.CO/login?a=1');
      expect(hostOf(uri), 'example-isr-post.co');
    });
  });
}
