import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { ApiError, errorResponse, toEnvelope } from '../src/errors.ts';

describe('ApiError', () => {
  it('maps each code to the contract HTTP status', () => {
    assert.equal(new ApiError('BAD_REQUEST', 'm').status, 400);
    assert.equal(new ApiError('UNAUTHORIZED', 'm').status, 401);
    assert.equal(new ApiError('RATE_LIMITED', 'm').status, 429);
    assert.equal(new ApiError('UPSTREAM_TIMEOUT', 'm').status, 502);
    assert.equal(new ApiError('SCHEMA_INVALID', 'm').status, 502);
    assert.equal(new ApiError('CANCELLED', 'm').status, 499);
    assert.equal(new ApiError('INTERNAL', 'm').status, 500);
  });
});

describe('toEnvelope', () => {
  it('carries retryAfterMs for RATE_LIMITED only', () => {
    const limited = toEnvelope(
      new ApiError('RATE_LIMITED', 'slow down', 5000),
      'rid-1',
    );
    assert.equal(limited.status, 429);
    assert.equal(limited.body.error.code, 'RATE_LIMITED');
    assert.equal(limited.body.error.requestId, 'rid-1');
    assert.equal(limited.body.error.retryAfterMs, 5000);

    const bad = toEnvelope(new ApiError('BAD_REQUEST', 'nope'), 'rid-2');
    assert.equal(bad.body.error.retryAfterMs, undefined);
  });

  it('masks a non-ApiError as INTERNAL and does not leak its message', () => {
    const { status, body } = toEnvelope(
      new Error('stack trace with secret path'),
      'rid-3',
    );
    assert.equal(status, 500);
    assert.equal(body.error.code, 'INTERNAL');
    assert.equal(body.error.message, 'Unexpected server error.');
    assert.ok(!JSON.stringify(body).includes('secret path'));
  });
});

describe('errorResponse', () => {
  it('serialises the envelope and sets Retry-After seconds', async () => {
    const res = errorResponse(
      new ApiError('RATE_LIMITED', 'slow down', 60_000),
      'rid-4',
    );
    assert.equal(res.status, 429);
    assert.equal(res.headers.get('content-type'), 'application/json');
    assert.equal(res.headers.get('retry-after'), '60');
    const json = (await res.json()) as {
      error: { code: string; retryAfterMs: number };
    };
    assert.equal(json.error.code, 'RATE_LIMITED');
    assert.equal(json.error.retryAfterMs, 60_000);
  });
});
