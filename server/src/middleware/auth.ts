// T035: install-token presence/shape check. This is NOT authentication of a
// credential — the install token is a client-generated, user-resettable opaque
// value that only bounds casual runaway loops (research §11.3; analyze.openapi).
// We validate its presence and length (32–128) and nothing cryptographic.

import { ApiError } from '../errors.ts';

export const INSTALL_TOKEN_HEADER = 'X-Install-Token';
export const MIN_TOKEN_LEN = 32;
export const MAX_TOKEN_LEN = 128;

/// Returns the well-formed install token, or throws `UNAUTHORIZED` (401) if the
/// header is missing or its length is out of bounds.
export function requireInstallToken(request: Request): string {
  const token = request.headers.get(INSTALL_TOKEN_HEADER) ?? '';
  if (token.length < MIN_TOKEN_LEN || token.length > MAX_TOKEN_LEN) {
    throw new ApiError('UNAUTHORIZED', 'Missing or malformed install token.');
  }
  return token;
}
