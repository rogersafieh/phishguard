import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { ApiError } from '../src/errors.ts';
import {
  INSTALL_TOKEN_HEADER,
  MAX_TOKEN_LEN,
  MIN_TOKEN_LEN,
  requireInstallToken,
} from '../src/middleware/auth.ts';

function requestWithToken(token: string | null): Request {
  const headers = new Headers();
  if (token !== null) {
    headers.set(INSTALL_TOKEN_HEADER, token);
  }
  return new Request('https://proxy.example/v1/analyze', {
    method: 'POST',
    headers,
  });
}

describe('requireInstallToken', () => {
  it('accepts a well-formed token and returns it', () => {
    const token = 'a'.repeat(40);
    assert.equal(requireInstallToken(requestWithToken(token)), token);
    assert.equal(
      requireInstallToken(requestWithToken('b'.repeat(MIN_TOKEN_LEN))).length,
      MIN_TOKEN_LEN,
    );
    assert.equal(
      requireInstallToken(requestWithToken('c'.repeat(MAX_TOKEN_LEN))).length,
      MAX_TOKEN_LEN,
    );
  });

  it('rejects a missing token with UNAUTHORIZED', () => {
    assert.throws(
      () => requireInstallToken(requestWithToken(null)),
      (err: unknown) =>
        err instanceof ApiError &&
        err.code === 'UNAUTHORIZED' &&
        err.status === 401,
    );
  });

  it('rejects tokens that are too short or too long', () => {
    assert.throws(
      () => requireInstallToken(requestWithToken('x'.repeat(MIN_TOKEN_LEN - 1))),
      ApiError,
    );
    assert.throws(
      () => requireInstallToken(requestWithToken('y'.repeat(MAX_TOKEN_LEN + 1))),
      ApiError,
    );
  });
});
