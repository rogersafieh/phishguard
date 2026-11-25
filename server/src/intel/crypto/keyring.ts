// HMAC keying of indicators and lookup candidates (plan §3.2, §3.5; P4, S15).
//
// Every indicator, hold and lookup candidate reaches the database only as
//   HMAC-SHA256(key[version], match_type ‖ 0x00 ‖ canonical host)
// so no user-derived plaintext is ever bound as a query parameter or stored.
// This is defence in depth, NOT anonymity: whoever holds a key can test
// candidate values. Keys live only in the Workers secrets store, scoped to the
// intel databases, and rotate through a re-key generation (sync/rekey.ts).
//
// Uses WebCrypto, available in both workerd and Node.

import type { MatchType } from '../types.ts';

export interface KeyringEntry {
  readonly version: number;
  readonly key: CryptoKey;
}

/// All keys still in use. During a rotation it holds the old and the new key,
/// and lookups bind candidates under both, so no check can miss.
export interface Keyring {
  readonly entries: readonly KeyringEntry[];
}

const encoder = new TextEncoder();

export async function importHmacKey(version: number, raw: Uint8Array): Promise<KeyringEntry> {
  if (!Number.isInteger(version) || version < 1) throw new Error('key version must be a positive integer');
  if (raw.byteLength < 32) throw new Error('HMAC key must be at least 32 bytes');
  const key = await crypto.subtle.importKey('raw', raw, { name: 'HMAC', hash: 'SHA-256' }, false, [
    'sign',
  ]);
  return { version, key };
}

export function keyringEntry(keyring: Keyring, version: number): KeyringEntry | undefined {
  return keyring.entries.find((entry) => entry.version === version);
}

/// Lowercase hex HMAC of one (match type, canonical value) pair.
export async function indicatorKey(
  entry: KeyringEntry,
  matchType: MatchType,
  value: string,
): Promise<string> {
  const mac = await crypto.subtle.sign('HMAC', entry.key, encoder.encode(`${matchType}\u0000${value}`));
  return toHex(new Uint8Array(mac));
}

function toHex(bytes: Uint8Array): string {
  let out = '';
  for (const byte of bytes) out += byte.toString(16).padStart(2, '0');
  return out;
}

/// SHA-256 of raw feed bytes, lowercase hex (generation content identity).
export async function contentSha256(bytes: Uint8Array): Promise<string> {
  return toHex(new Uint8Array(await crypto.subtle.digest('SHA-256', bytes)));
}
