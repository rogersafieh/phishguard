// Independent IDNA check for FR-25 hostnames (security review S21, S30).
//
// WHY A SECOND IMPLEMENTATION
// ---------------------------
// `validateHostname` first asks the runtime's own WHATWG `URL` for the
// canonical form. That is not enough on its own: on 2026-11-25 the local
// workerd toolchain (1.20260815.1) accepted the invalid A-label `xn--zz.com`,
// which the URL Standard rejects. The server's input contract must hold
// against modified clients and direct API calls whatever the runtime's URL
// does, so every value must ALSO pass tr46, the UTS #46 implementation behind
// whatwg-url (the URL Standard's reference implementation), maintained by the
// jsdom project. No Punycode or IDNA logic is written here (owner instruction,
// D11): tr46 decodes each `xn--` label with punycode.js, then validates the
// decoded label (NFC, status table, combining marks, ContextJ, Bidi) and
// re-encodes it.
//
// The options are exactly the URL Standard's "domain to ASCII" with
// beStrict = false, so a conforming runtime and tr46 agree on every input.
// Where they disagree (a runtime bug, or different Unicode versions), the
// caller refuses the value: it fails closed and never reports a no-match.
//
// Pure; never throws; never logs.

import tr46 from 'tr46';

const WHATWG_DOMAIN_TO_ASCII = Object.freeze({
  checkHyphens: false,
  checkBidi: true,
  checkJoiners: true,
  useSTD3ASCIIRules: false,
  transitionalProcessing: false,
  verifyDNSLength: false,
  ignoreInvalidPunycode: false,
});

/// The URL Standard's domain-to-ASCII of [value] per tr46, or null if UTS #46
/// processing records an error.
export function referenceDomainToAscii(value: string): string | null {
  try {
    return tr46.toASCII(value, WHATWG_DOMAIN_TO_ASCII);
  } catch {
    return null;
  }
}
