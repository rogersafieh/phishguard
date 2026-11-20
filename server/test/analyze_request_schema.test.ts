// T045 unit tests for the AnalyzeRequest schema and its parser, including the
// privacy requirement that a rejection never carries the submitted value.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { ApiError } from '../src/errors.ts';
import {
  AnalyzeRequestSchema,
  MAX_TEXT_LENGTH,
  parseAnalyzeRequest,
} from '../src/schemas/analyze_request.ts';

const REQUEST_ID = '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f';

function body(overrides: Record<string, unknown> = {}): unknown {
  return {
    requestId: REQUEST_ID,
    text: 'דחוף! אמת את פרטי התשלום.',
    localeHint: 'he',
    clientVersion: '1.0.0+1',
    ...overrides,
  };
}

function jsonRequest(raw: string): Request {
  return new Request('https://proxy.example/v1/analyze', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: raw,
  });
}

describe('AnalyzeRequestSchema', () => {
  it('accepts a valid body', () => {
    assert.equal(AnalyzeRequestSchema.safeParse(body()).success, true);
  });

  it('defaults localeHint to he', () => {
    const parsed = AnalyzeRequestSchema.safeParse({
      requestId: REQUEST_ID,
      text: 'שלום',
      clientVersion: '1.0.0+1',
    });
    assert.equal(parsed.success, true);
    assert.equal(parsed.data?.localeHint, 'he');
  });

  it('accepts a region-qualified locale', () => {
    assert.equal(
      AnalyzeRequestSchema.safeParse(body({ localeHint: 'en-US' })).success,
      true,
    );
  });

  it('accepts text at both bounds', () => {
    assert.equal(AnalyzeRequestSchema.safeParse(body({ text: 'א' })).success, true);
    assert.equal(
      AnalyzeRequestSchema.safeParse(body({ text: 'א'.repeat(MAX_TEXT_LENGTH) }))
        .success,
      true,
    );
  });

  const invalid: Array<[string, unknown]> = [
    ['empty text', body({ text: '' })],
    ['whitespace-only text', body({ text: ' \t\n ' })],
    ['over-long text', body({ text: 'א'.repeat(MAX_TEXT_LENGTH + 1) })],
    ['non-string text', body({ text: 42 })],
    ['missing requestId', { text: 'שלום', clientVersion: '1.0.0+1' }],
    ['non-uuid requestId', body({ requestId: 'abc' })],
    ['uuid v1 requestId', body({ requestId: '9f4a1e02-3c14-1b9b-8a7a-9d7c0b2d3e1f' })],
    ['bad uuid variant', body({ requestId: '9f4a1e02-3c14-4b9b-0a7a-9d7c0b2d3e1f' })],
    ['missing clientVersion', { requestId: REQUEST_ID, text: 'שלום' }],
    ['bad clientVersion', body({ clientVersion: '1.0' })],
    ['bad localeHint', body({ localeHint: 'HEB' })],
    ['unknown extra field', body({ extra: true })],
    ['null body', null],
    ['array body', []],
  ];

  for (const [name, value] of invalid) {
    it(`rejects ${name}`, () => {
      assert.equal(AnalyzeRequestSchema.safeParse(value).success, false);
    });
  }
});

describe('parseAnalyzeRequest', () => {
  it('returns the parsed body on success', async () => {
    const parsed = await parseAnalyzeRequest(
      jsonRequest(JSON.stringify(body())),
    );
    assert.equal(parsed.requestId, REQUEST_ID);
    assert.equal(parsed.localeHint, 'he');
  });

  it('throws 400 BAD_REQUEST on unparseable JSON', async () => {
    await assert.rejects(
      parseAnalyzeRequest(jsonRequest('{not json')),
      (error: unknown) =>
        error instanceof ApiError &&
        error.code === 'BAD_REQUEST' &&
        error.status === 400,
    );
  });

  it('never includes the submitted value in the error message', async () => {
    const secret = 'SECRET-PASTED-NEEDLE-12345';
    await assert.rejects(
      parseAnalyzeRequest(
        jsonRequest(JSON.stringify(body({ text: secret, clientVersion: 'bad' }))),
      ),
      (error: unknown) => {
        assert.ok(error instanceof ApiError);
        assert.ok(!error.message.includes(secret));
        assert.ok(!JSON.stringify(error).includes(secret));
        return true;
      },
    );
  });
});
