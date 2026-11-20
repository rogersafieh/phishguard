import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { ApiError } from '../src/errors.ts';
import { normaliseHost, redactSnippet } from '../src/routes/sanitize.ts';

describe('normaliseHost', () => {
  it('lowercases a bare hostname', () => {
    assert.equal(normaliseHost('Example-ISR-Post.CO'), 'example-isr-post.co');
    assert.equal(normaliseHost('  a.co  '), 'a.co');
    assert.equal(normaliseHost('sub.domain.example.com'), 'sub.domain.example.com');
  });

  const rejected: Array<[string, string]> = [
    ['a scheme', 'https://evil.example'],
    ['a path', 'evil.example/login'],
    ['a query', 'evil.example?x=1'],
    ['a port', 'evil.example:8080'],
    ['credentials', 'user:pass@evil.example'],
    ['whitespace inside', 'evil .example'],
    ['empty', ''],
    ['a javascript scheme', 'javascript:alert(1)'],
    ['a data scheme', 'data:text/html;base64,AAA'],
  ];

  for (const [name, host] of rejected) {
    it(`rejects ${name} as SCHEMA_INVALID (keeps findings inert)`, () => {
      assert.throws(
        () => normaliseHost(host),
        (error: unknown) =>
          error instanceof ApiError && error.code === 'SCHEMA_INVALID',
      );
    });
  }
});

describe('redactSnippet', () => {
  it('masks runs of four or more digits', () => {
    assert.equal(redactSnippet('כרטיס 4580123412341234'), 'כרטיס ••••••••••••••••');
    assert.equal(redactSnippet('code 123456 now'), 'code •••••• now');
  });

  it('leaves short digit groups and plain text alone', () => {
    assert.equal(redactSnippet('שלם 15 ₪ עד 3 בחודש'), 'שלם 15 ₪ עד 3 בחודש');
    assert.equal(redactSnippet('no digits here'), 'no digits here');
  });

  it('preserves length so the 120-char bound still holds', () => {
    const input = 'x'.repeat(10) + '1234567890';
    assert.equal(redactSnippet(input).length, input.length);
  });
});
