// T413: the CheckUrlRequest contract (FR-24, spec §3.1).
//
// The privacy assertion at the end is the important one: a validation failure
// must never echo the submitted value, because the value is a URL that may
// carry a one-time code or a session token (NFR-07).

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  CheckUrlRequestSchema,
  MAX_CHECK_URL_TEXT_LENGTH,
  parseCheckUrlRequest,
} from '../src/schemas/check_url_request.ts';
import { ApiError } from '../src/errors.ts';

const REQUEST_ID = '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f';

function body(overrides: Record<string, unknown> = {}): unknown {
  return {
    requestId: REQUEST_ID,
    text: 'https://example.com/',
    clientVersion: '1.0.0',
    ...overrides,
  };
}

function request(raw: string): Request {
  return new Request('https://proxy.example/v1/check-url', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: raw,
  });
}

describe('CheckUrlRequest accepts exactly the documented shape', () => {
  it('accepts a minimal valid body', () => {
    assert.equal(CheckUrlRequestSchema.safeParse(body()).success, true);
  });

  it('accepts a build-numbered semver', () => {
    assert.equal(
      CheckUrlRequestSchema.safeParse(body({ clientVersion: '1.2.3+45' }))
        .success,
      true,
    );
  });

  it('accepts text at exactly the cap', () => {
    const text = `https://example.com/${'a'.repeat(
      MAX_CHECK_URL_TEXT_LENGTH - 20,
    )}`;
    assert.equal(text.length, MAX_CHECK_URL_TEXT_LENGTH);
    assert.equal(CheckUrlRequestSchema.safeParse(body({ text })).success, true);
  });

  it('accepts Hebrew text around the link', () => {
    assert.equal(
      CheckUrlRequestSchema.safeParse(
        body({ text: 'לחצו כאן בדחיפות https://example.com/x' }),
      ).success,
      true,
    );
  });
});

describe('CheckUrlRequest rejects everything else', () => {
  const REJECTED: Array<{ why: string; value: unknown }> = [
    { why: 'empty text', value: body({ text: '' }) },
    { why: 'whitespace-only text', value: body({ text: '   \n\t ' }) },
    {
      why: 'text one character over the cap',
      value: body({ text: 'a'.repeat(MAX_CHECK_URL_TEXT_LENGTH + 1) }),
    },
    { why: 'missing text', value: { requestId: REQUEST_ID, clientVersion: '1.0.0' } },
    { why: 'missing requestId', value: body({ requestId: undefined }) },
    { why: 'requestId not a UUIDv4', value: body({ requestId: 'not-a-uuid' }) },
    {
      why: 'requestId is a UUIDv1',
      value: body({ requestId: '9f4a1e02-3c14-1b9b-8a7a-9d7c0b2d3e1f' }),
    },
    { why: 'missing clientVersion', value: body({ clientVersion: undefined }) },
    { why: 'clientVersion not semver', value: body({ clientVersion: 'v1' }) },
    { why: 'text is a number', value: body({ text: 42 }) },
    { why: 'text is an array', value: body({ text: ['https://example.com/'] }) },
    { why: 'body is a string', value: '"https://example.com/"' },
    { why: 'body is null', value: null },
    { why: 'body is an array', value: [body()] },
    // `.strict()`: an unexpected field is a contract mismatch, not something
    // to quietly ignore. It is also how an attempt to smuggle `localeHint` or
    // a provider option into this route is refused.
    { why: 'an unknown field', value: body({ localeHint: 'he' }) },
    { why: 'an injected riskLevel', value: body({ riskLevel: 'low' }) },
    { why: 'an injected url field', value: body({ url: 'https://x.example/' }) },
  ];

  for (const testCase of REJECTED) {
    it(`rejects ${testCase.why}`, () => {
      assert.equal(
        CheckUrlRequestSchema.safeParse(testCase.value).success,
        false,
      );
    });
  }

  it('the cap is smaller than the analyze cap, by design', async () => {
    // Data minimisation: a link is not a message, so less is received
    // (Constitution VI, spec §3.1).
    const { MAX_TEXT_LENGTH } = await import(
      '../src/schemas/analyze_request.ts'
    );
    assert.ok(
      MAX_CHECK_URL_TEXT_LENGTH < MAX_TEXT_LENGTH,
      'the link-check cap must stay below the message cap',
    );
  });
});

describe('a validation failure never echoes the submitted value', () => {
  const SECRET = 'https://bank.example/reset?token=SUPER_SECRET_VALUE_42';

  it('says nothing about the text on a schema failure', async () => {
    // The text is valid but `clientVersion` is not, so the whole body —
    // including the URL — passes through zod and could end up in an issue.
    const raw = JSON.stringify({
      requestId: REQUEST_ID,
      text: SECRET,
      clientVersion: 'nope',
    });
    await assert.rejects(
      () => parseCheckUrlRequest(request(raw)),
      (error: unknown) => {
        assert.ok(error instanceof ApiError);
        assert.equal(error.code, 'BAD_REQUEST');
        const serialised = `${error.message}${JSON.stringify(error)}`;
        assert.ok(
          !serialised.includes('SUPER_SECRET_VALUE_42'),
          'the error leaked the submitted URL',
        );
        assert.ok(!serialised.includes('bank.example'));
        return true;
      },
    );
  });

  it('says nothing about the body on unparseable JSON', async () => {
    await assert.rejects(
      () => parseCheckUrlRequest(request(`{"text": "${SECRET}"`)),
      (error: unknown) => {
        assert.ok(error instanceof ApiError);
        assert.equal(error.code, 'BAD_REQUEST');
        assert.ok(!error.message.includes('SUPER_SECRET_VALUE_42'));
        return true;
      },
    );
  });

  it('returns the parsed body unchanged on success', async () => {
    const parsed = await parseCheckUrlRequest(
      request(JSON.stringify(body({ text: 'https://example.com/a' }))),
    );
    assert.equal(parsed.text, 'https://example.com/a');
    assert.equal(parsed.requestId, REQUEST_ID);
    assert.equal(parsed.clientVersion, '1.0.0');
  });
});
