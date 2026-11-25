// T530: server re-validation of the FR-25 `hostname` field (FR-25.4, S20).
//
// CONTRACT
// --------
// specs/005-threat-intelligence/contracts/hostname-vectors.v2.json. Every
// server expectation in that file is asserted by test/intel/hostname.test.ts
// (Node) and test-workers/intel.spec.ts (workerd). The vectors were generated
// from the same WHATWG parser (ada) this function relies on, so a runtime that
// parses differently fails loudly instead of checking a different host. The
// value must also pass the independent tr46 check (idna_reference.ts), so a
// runtime that is too permissive cannot widen what the server accepts.
//
// WHY "EQUAL TO ITS OWN CANONICAL FORM" AND NOT "CANONICALISE IT"
// --------------------------------------------------------------
// The device shows the user the exact value it sends. If the server quietly
// re-canonicalised a sloppy value, the host checked could differ from the host
// the user approved. Refusing anything non-canonical keeps the two identical
// (security review S21) and makes a divergent client fail visibly.
//
// PRIVACY: the result never carries the rejected value, and nothing here logs.

import { hasListedSuffix, publicSuffixOf, registrableDomainOf } from '../../url/psl.ts';
import type { UnsupportedReason } from '../types.ts';
import { referenceDomainToAscii } from './idna_reference.ts';

export const MAX_HOSTNAME_FIELD_LENGTH = 255;
export const MAX_HOSTNAME_LENGTH = 253;
export const MAX_LABEL_LENGTH = 63;

const LDH_LABEL = /^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$/;
const CANONICAL_IPV4 = /^\d{1,3}(\.\d{1,3}){3}$/;
// Any of these can only mean the value carries more than a hostname.
const NOT_A_HOSTNAME = /[\s/?#@\\%]/;

export type HostnameValidation =
  | { readonly outcome: 'bad_request' }
  | { readonly outcome: 'unsupported'; readonly reason: UnsupportedReason }
  | {
      readonly outcome: 'accepted';
      readonly hostname: string;
      readonly registrableDomain: string;
      readonly publicSuffix: string;
    };

const BAD_REQUEST: HostnameValidation = Object.freeze({ outcome: 'bad_request' });

function unsupported(reason: UnsupportedReason): HostnameValidation {
  return { outcome: 'unsupported', reason };
}

/// Validates a submitted `hostname`. Pure; never throws; never logs.
export function validateHostname(value: unknown): HostnameValidation {
  if (typeof value !== 'string') return BAD_REQUEST;
  if (value.length === 0 || value.length > MAX_HOSTNAME_FIELD_LENGTH) return BAD_REQUEST;
  if (value.endsWith('.')) return BAD_REQUEST;
  if (NOT_A_HOSTNAME.test(value)) return BAD_REQUEST;
  // A colon is legal only inside a bracketed IPv6 literal.
  if (!value.startsWith('[') && value.includes(':')) return BAD_REQUEST;

  let canonical: string;
  try {
    canonical = new URL(`https://${value}/`).hostname;
  } catch {
    return BAD_REQUEST;
  }
  if (canonical !== value) return BAD_REQUEST;

  // Defence in depth: a correct client classifies IP literals on the device
  // and sends nothing (spec FR-25.2).
  if (value.startsWith('[') || CANONICAL_IPV4.test(value)) return unsupported('ip_literal');

  // The runtime's URL is not trusted alone (S30): the value must also be its
  // own domain-to-ASCII under an independent UTS #46 implementation. An
  // invalid A-label such as `xn--zz.com` fails here even where the runtime
  // accepts it.
  if (referenceDomainToAscii(value) !== value) return BAD_REQUEST;

  const labels = value.split('.');
  if (
    value.length > MAX_HOSTNAME_LENGTH ||
    labels.some((label) => label.length === 0 || label.length > MAX_LABEL_LENGTH)
  ) {
    return BAD_REQUEST;
  }
  if (labels.some((label) => !LDH_LABEL.test(label))) return unsupported('non_ldh_label');
  if (!hasListedSuffix(value)) return unsupported('no_listed_public_suffix');

  const registrableDomain = registrableDomainOf(value);
  const publicSuffix = publicSuffixOf(value);
  if (registrableDomain === null || publicSuffix === null) return unsupported('is_public_suffix');

  return { outcome: 'accepted', hostname: value, registrableDomain, publicSuffix };
}
