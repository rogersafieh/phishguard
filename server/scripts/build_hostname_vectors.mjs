// Reference generator for Feature 005's shared hostname test vectors, v2.
//
// Expected values are COMPUTED from the server's real behaviour — the WHATWG
// URL parser (ada, bundled in Node), the independent tr46 check, and the
// server's vendored Public Suffix List — never written by hand. Local
// only: no network. Writes the contract JSON with writeFileSync (never via a
// shell redirect, which can re-encode the non-ASCII inputs).
//
// Usage (from server/): node --experimental-strip-types scripts/build_hostname_vectors.mjs src/url/psl.ts ../specs/005-threat-intelligence/contracts/hostname-vectors.v2.json

import { writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { createRequire } from 'node:module';
import { pathToFileURL } from 'node:url';

const pslPath = process.argv[2];
const outPath = process.argv[3];
const { hasListedSuffix, registrableDomainOf, publicSuffixOf, PUBLIC_SUFFIX_LIST_VERSION } =
  await import(pathToFileURL(resolve(pslPath)).href);

// The server's independent UTS #46 check (src/intel/hostname/idna_reference.ts,
// security review S30), and punycode.js — used ONLY to construct malformed
// A-label inputs below, never to decide an expected value.
const require = createRequire(import.meta.url);
const tr46 = require('tr46');
const punycode = require('punycode/');
const TR46_VERSION = require('tr46/package.json').version;
const WHATWG_DOMAIN_TO_ASCII = {
  checkHyphens: false, checkBidi: true, checkJoiners: true, useSTD3ASCIIRules: false,
  transitionalProcessing: false, verifyDNSLength: false, ignoreInvalidPunycode: false,
};
const reference = (h) => tr46.toASCII(h, WHATWG_DOMAIN_TO_ASCII);
const runtime = (h) => {
  try {
    return new URL(`https://${h}/`).hostname;
  } catch {
    return null;
  }
};

const MAX_HOST = 253;
const MAX_LABEL = 63;
const MAX_FIELD = 255;
const LDH = /^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$/;
const IPV4 = /^\d{1,3}(\.\d{1,3}){3}$/;

/**
 * Client stage: one extracted link → hostname, or a local outcome that sends
 * nothing. Mirrors lib/domain/intel/hostname/normalise.dart.
 */
function client(input) {
  // WHATWG strips leading and trailing C0 controls and spaces before parsing.
  const raw = input.replace(/^[\u0000- ]+|[\u0000- ]+$/g, '');
  // A scheme is present when the text starts with `scheme:` AND either `//`
  // follows, or the scheme contains no dot. So `bank.co.il:443/x` is a host
  // with a port, while `javascript:` and `mailto:` are schemes.
  const m = /^([a-z][a-z0-9+.-]*):/i.exec(raw);
  const hasScheme = m !== null && (raw.slice(m[0].length).startsWith('//') || !m[1].includes('.'));
  if (hasScheme && !/^https?$/i.test(m[1])) return { outcome: 'unsupported_scheme' };
  let url;
  try {
    url = new URL(hasScheme ? raw : `https://${raw}`);
  } catch {
    return { outcome: 'malformed' };
  }
  let host = url.hostname;
  if (host === '') return { outcome: 'malformed' };
  if (host.startsWith('[') || IPV4.test(host)) return { outcome: 'ip_literal' };
  if (host.endsWith('.')) host = host.slice(0, -1); // exactly one trailing dot
  if (host === '' || host.endsWith('.')) return { outcome: 'malformed' };
  if (host.length > MAX_HOST) return { outcome: 'malformed' };
  if (host.split('.').some((l) => l.length === 0 || l.length > MAX_LABEL)) {
    return { outcome: 'malformed' };
  }
  return { outcome: 'hostname', hostname: host };
}

/** Server stage: validate a submitted `hostname` field. */
function server(h) {
  if (typeof h !== 'string' || h.length === 0 || h.length > MAX_FIELD) return { outcome: 'bad_request' };
  if (h.endsWith('.')) return { outcome: 'bad_request' };
  if (/[\s/?#@\\%]/.test(h)) return { outcome: 'bad_request' };
  if (!h.startsWith('[') && h.includes(':')) return { outcome: 'bad_request' };
  let canonical;
  try {
    canonical = new URL(`https://${h}/`).hostname;
  } catch {
    return { outcome: 'bad_request' };
  }
  if (canonical !== h) return { outcome: 'bad_request' };
  if (h.startsWith('[') || IPV4.test(h)) return { outcome: 'unsupported', reason: 'ip_literal' };
  if (reference(h) !== h) return { outcome: 'bad_request' };
  const labels = h.split('.');
  if (h.length > MAX_HOST || labels.some((l) => l.length === 0 || l.length > MAX_LABEL)) {
    return { outcome: 'bad_request' };
  }
  if (labels.some((l) => !LDH.test(l))) return { outcome: 'unsupported', reason: 'non_ldh_label' };
  if (!hasListedSuffix(h)) return { outcome: 'unsupported', reason: 'no_listed_public_suffix' };
  const registrable = registrableDomainOf(h);
  if (registrable === null) return { outcome: 'unsupported', reason: 'is_public_suffix' };
  return { outcome: 'accepted', hostname: h, registrableDomain: registrable, publicSuffix: publicSuffixOf(h) };
}

const label63 = 'a'.repeat(63);
const label64 = 'a'.repeat(64);
const longHost = `${'abcdefghij.'.repeat(23)}example.com`; // 264 chars
// Exactly 253 characters: three 63-char labels + 3 dots (192), a 57-char
// label, then '.com' (4).
const host253 = `${label63}.${label63}.${label63}.${'a'.repeat(57)}.com`;
const host254 = `a${host253}`;
if (host253.length !== 253 || host254.length !== 254) throw new Error('boundary host length');

const clientCases = [
  // — ordinary structure —
  ['ascii-path-query-fragment', 'https://www.example.co.il/path?q=1#frag'],
  ['uppercase', 'HTTPS://WWW.Example.CO.IL/'],
  ['http-scheme', 'http://Example.com/'],
  ['no-scheme', 'example.co.il'],
  ['no-scheme-with-path', 'example.co.il/login?token=abc'],
  ['no-scheme-with-port', 'bank.co.il:443/login'],
  ['userinfo-and-port-dropped', 'https://user:pass@login.example.com:8443/x'],
  ['default-port-dropped', 'https://example.com:443/'],
  ['subdomains-preserved', 'https://a.b.c.example.com/'],
  ['trailing-dot', 'https://example.com./'],
  ['double-trailing-dot', 'https://example.com../'],
  ['leading-dot', 'https://.example.com/'],
  ['empty-label', 'https://a..example.com/'],
  ['extra-slashes', 'https:///nohost.example.com'],
  ['surrounding-whitespace', '  https://example.com/  '],
  // — deceptive authority boundaries —
  ['brand-as-userinfo', 'https://bankleumi.co.il@attacker.example.com/login'],
  ['multiple-at', 'https://a@b@attacker.example.com/'],
  ['backslash-before-at', 'https://attacker.example.com\\@bank.co.il/'],
  ['embedded-brand-subdomain', 'https://bankleumi.co.il.evil.ru/login'],
  ['tab-inside-host', 'https://ex\tample.com/'],
  ['newline-inside-host', 'https://ex\nample.com/'],
  ['percent-encoded-host', 'https://ex%61mple.com/'],
  ['percent-encoded-dot', 'https://example%2Ecom/'],
  ['percent-encoded-slash', 'https://bank.co.il%2F.evil.example/'],
  ['percent-encoded-nul', 'https://exa%00mple.com/'],
  ['c0-control-in-host', 'https://exa\u0001mple.com/'],
  // — Unicode and IDNA —
  ['cyrillic-homograph', 'https://аррӏе.com/login'],
  ['mixed-script-homograph', 'https://pаypal.com/'],
  ['hebrew-idn-co-il', 'https://בדיקה.co.il/'],
  ['hebrew-israel-tld', 'https://דוגמה.ישראל/'],
  ['fullwidth-maps-to-ascii', 'https://ｗｗｗ.ｅｘａｍｐｌｅ.ｃｏｍ/'],
  ['fullwidth-gov-il', 'https://ＧＯＶ.il/'],
  ['ideographic-full-stop', 'https://example。com/'],
  ['fullwidth-full-stop', 'https://example．com/'],
  ['soft-hyphen-vanishes', 'https://ba­nk.co.il/'],
  ['zero-width-joiner', 'https://ba‍nk.co.il/'],
  ['zero-width-space', 'https://ba​nk.co.il/'],
  ['german-umlaut', 'https://Bücher.de/'],
  ['sharp-s-nontransitional', 'https://ß.de/'],
  ['emoji', 'https://☃.net/'],
  ['already-punycode', 'https://xn--80ak6aa92e.com/'],
  ['uppercase-punycode', 'https://XN--80AK6AA92E.com/'],
  ['invalid-punycode', 'https://xn--zz.com/'],
  ['bidi-mixed-label', 'https://אבc.com/'],
  ['bidi-override', 'https://bank‮moc.li‬/x'],
  // — v2.1: malformed A-labels the client receives as text —
  ['empty-a-label', 'https://xn--.com/'],
  ['a-label-decodes-to-ascii', 'https://xn--abc-.com/'],
  ['a-label-overflow', 'https://xn--99999999.com/'],
  ['a-label-with-unicode', 'https://xn--ü.com/'],
  ['a-label-uppercase-digits', 'https://xn--BCHER-KVA.de/'],
  ['invalid-punycode-uppercase-prefix', 'https://XN--ZZ.com/'],
  ['hyphens-in-positions-3-4', 'https://ab--cd.com/'],
  ['single-hyphen-xn-prefix', 'https://xn-abc.com/'],
  // — v2.1: Unicode edge cases (\u escapes: no invisible code point is literal here) —
  ['nfd-input-normalised', 'https://über.de/'],
  ['combining-mark-first', 'https://́a.com/'],
  ['zwnj-without-context', 'https://a‌b.com/'],
  ['zwnj-after-virama', 'https://क्‌ष.com/'],
  ['variation-selector-ignored', 'https://a️.com/'],
  ['unassigned-code-point', 'https://͸.com/'],
  ['private-use-code-point', 'https://.com/'],
  ['disallowed-symbol', 'https://a⒈.com/'],
  ['greek-final-sigma', 'https://ς.com/'],
  ['capital-sharp-s', 'https://ẞ.de/'],
  ['turkish-dotless-i', 'https://ı.com/'],
  ['hebrew-label-ending-digits', 'https://אב123.co.il/'],
  ['hebrew-label-starting-digit', 'https://1א.co.il/'],
  ['arabic-and-extended-digits-mixed', 'https://ا١۱.com/'],
  ['hebrew-with-niqqud', 'https://שָׁלוֹם.co.il/'],
  // — v2.1: deceptive label and authority boundaries —
  ['halfwidth-ideographic-stop', 'https://bank｡co.il/'],
  ['fullwidth-solidus', 'https://bank.co.il／evil.example/'],
  ['fullwidth-commercial-at', 'https://bank.co.il＠evil.example/'],
  ['fullwidth-colon', 'https://bank.co.il：443/'],
  ['fraction-slash', 'https://bank.co.il⁄evil.example/'],
  ['division-slash', 'https://bank.co.il∕evil.example/'],
  ['one-dot-leader', 'https://bank․co.il/'],
  ['trailing-ideographic-stop', 'https://example.com。/'],
  ['bidi-isolate-in-host', 'https://bank⁦.co.il/'],
  ['word-joiner-in-host', 'https://ba⁠nk.co.il/'],
  // — IP literals (decided on the device, nothing sent) —
  ['ipv4', 'https://192.0.2.10/login'],
  ['obfuscated-ipv4-hex', 'https://0x7f.1/'],
  ['decimal-ipv4', 'https://3232235777/'],
  ['five-part-ipv4', 'https://1.2.3.4.5/'],
  ['ipv6', 'https://[2001:db8::1]/'],
  ['ipv6-malformed', 'https://[2001:db8::zz]/'],
  // — suffix cases (decided by the server) —
  ['single-label', 'https://localhost/'],
  ['unlisted-tld', 'https://intranet.corp/'],
  ['public-suffix-itself', 'https://co.il/'],
  ['private-suffix-itself', 'https://github.io/'],
  ['private-suffix-tenant', 'https://x.github.io/'],
  ['underscore-label', 'https://a_b.example.com/'],
  ['leading-hyphen-label', 'https://-x.example.com/'],
  ['space-in-host', 'https://exa mple.com/'],
  // — schemes —
  ['javascript-scheme', 'javascript:alert(1)'],
  ['data-scheme', 'data:text/html,<b>x</b>'],
  ['mailto-scheme', 'mailto:someone@example.com'],
  ['ftp-scheme', 'ftp://files.example.com/'],
  ['scheme-without-dot-and-port', 'localhost:8080'],
  // — length boundaries —
  ['label-exactly-63', `https://${label63}.com/`],
  ['label-too-long', `https://${label64}.com/`],
  ['host-exactly-253', `https://${host253}/`],
  ['host-254', `https://${host254}/`],
  ['host-too-long', `https://${longHost}/`],
];

const clientVectors = clientCases.map(([id, input]) => {
  const c = client(input);
  const entry = { id, input, client: c };
  if (c.outcome === 'hostname') entry.server = server(c.hostname);
  return entry;
});

// Submissions a correct client never makes; the server must handle them.
const serverOnly = [
  ['uppercase', 'WWW.EXAMPLE.COM'],
  ['trailing-dot', 'example.com.'],
  ['leading-whitespace', ' example.com'],
  ['trailing-slash', 'example.com/'],
  ['tab-inside', 'exa\tmple.com'],
  ['unicode-not-a-label', 'аррӏе.com'],
  ['fullwidth', 'ｅｘａｍｐｌｅ.com'],
  ['ideographic-dot', 'example。com'],
  ['soft-hyphen', 'ba­nk.co.il'],
  ['uppercase-punycode', 'XN--80AK6AA92E.com'],
  ['invalid-punycode', 'xn--zz.com'],
  ['has-scheme', 'https://example.com'],
  ['has-path', 'example.com/path'],
  ['has-query', 'example.com?x=1'],
  ['has-fragment', 'example.com#x'],
  ['has-userinfo', 'user@example.com'],
  ['has-port', 'example.com:443'],
  ['percent-encoded', 'ex%61mple.com'],
  ['control-character', 'exa\u0001mple.com'],
  ['empty', ''],
  ['empty-label', 'a..example.com'],
  ['label-too-long', `${label64}.com`],
  ['host-exactly-253', host253],
  ['host-254', host254],
  ['host-too-long', longHost],
  ['over-field-limit', 'a'.repeat(256)],
  ['whitespace', 'exa mple.com'],
  ['accepted-canonical', 'www.example.co.il'],
  ['accepted-punycode', 'xn--80ak6aa92e.com'],
  ['accepted-hebrew-co-il', 'xn--5dbedt4e.co.il'],
  ['accepted-private-tenant', 'x.github.io'],
  ['ipv4-literal', '192.0.2.10'],
  ['ipv4-non-canonical', '3232235777'],
  ['ipv6-literal', '[2001:db8::1]'],
  ['ipv6-non-canonical', '[2001:0db8::1]'],
  ['non-ldh', 'a_b.example.com'],
  ['no-listed-suffix', 'localhost'],
  ['is-public-suffix', 'co.il'],
  ['is-private-public-suffix', 'github.io'],
  // — v2.1: malformed A-labels a modified client could submit (S30). Each
  // one is lowercase LDH, so only real IDNA validation can refuse it. —
  ['xn-empty', 'xn--.com'],
  ['xn-decodes-to-ascii', 'xn--abc-.com'],
  ['xn-overflow', 'xn--99999999.com'],
  ['xn-unicode-in-label', 'xn--ü.com'],
  ['xn-mixed-case-body', 'xn--BCHER-kva.de'],
  ['xn-uppercase-prefix', 'XN--zz.com'],
  ['xn-invalid-in-subdomain', 'xn--zz.example.com'],
  ['xn-invalid-in-tld', 'example.xn--zz'],
  ['xn-hyphens-3-4-valid', 'ab--cd.com'],
  ['xn-valid-emoji', 'xn--ls8h.la'],
  ['xn-valid-hebrew-tld', 'xn--4dbrk0ce.xn--4dbrk0ce'],
  ...[
    // Decodable A-labels whose decoded label breaks a UTS #46 rule. The
    // inputs are built with punycode.js, the encoder tr46 uses.
    ['xn-encodes-disallowed', 'a⒈'],
    ['xn-encodes-uppercase', 'Über'],
    ['xn-encodes-nfd', 'über'],
    ['xn-encodes-combining-first', '́a'],
    ['xn-encodes-zwnj-no-context', 'a‌b'],
    ['xn-encodes-bidi-violation', '1א'],
    ['xn-encodes-private-use', ''],
    ['xn-encodes-unassigned', '͸x'],
    ['xn-encodes-full-stop-variant', 'a．b'],
    ['xn-encodes-soft-hyphen', 'ba­nk'],
    ['xn-encodes-bidi-override', 'bank‮'],
    // ada 3.4.4 accepts these two; tr46 refuses them (Bidi rules 5 and 1).
    ['xn-encodes-ltr-label-with-hebrew', 'aא'],
    ['xn-encodes-rtl-label-starting-hyphen', '-א'],
  ].map(([id, decoded]) => [id, `xn--${punycode.encode(decoded)}.com`]),
].map(([id, hostname]) => ({ id, hostname, server: server(hostname) }));

// Reference cross-check (client/server disagreement): every Unicode domain
// here must get the same answer from ada (Node's URL) and tr46. A difference
// is either a Unicode-version gap or a bug; the generator refuses to write a
// contract that contains one unless it is listed, with its server outcome.
const idnaCases = [
  ['hebrew', 'בדיקה.co.il'],
  ['hebrew-tld', 'דוגמה.ישראל'],
  ['hebrew-niqqud', 'שָׁלוֹם.co.il'],
  ['arabic', 'مثال.com'],
  ['persian-zwnj', 'نامه‌ای.com'],
  ['devanagari-virama-zwnj', 'क्‌ष.com'],
  ['cyrillic', 'аррӏе.com'],
  ['greek-final-sigma', 'ς.com'],
  ['sharp-s', 'ß.de'],
  ['capital-sharp-s', 'ẞ.de'],
  ['dotless-i', 'ı.com'],
  ['nfd', 'über.de'],
  ['emoji', '☃.net'],
  ['emoji-astral', '\u{1f4a9}.la'],
  ['cjk', '例え.jp'],
  ['thai', 'ไทย.com'],
  ['fullwidth', 'ｅｘａｍｐｌｅ.com'],
  ['variation-selector', 'a️.com'],
  ['combining-first', '́a.com'],
  ['zwnj-no-context', 'a‌b.com'],
  ['bidi-mixed-digits', 'ا١۱.com'],
  ['disallowed', 'a⒈.com'],
  ['unassigned', '͸.com'],
  ['private-use', '.com'],
  ['invalid-a-label', 'xn--zz.com'],
  // RFC 5893 Bidi rules, which the URL Standard applies (CheckBidi=true).
  ['bidi-rtl-label-starting-digit', '1א.co.il'],
  ['bidi-rtl-label-starting-hyphen', '-א.co.il'],
  ['bidi-ltr-label-ending-rtl', 'aא.com'],
  ['bidi-ltr-label-starting-digit', '1a.א.com'],
  ['bidi-rtl-label-ending-ltr', 'אa.co.il'],
  ['bidi-ltr-label-with-nsm', 'aָ.com'],
];
// Recorded 2026-11-25 (security review S30). ada 3.4.4 applies RFC 5893
// rule 1 and rule 5 only partly; tr46 applies them as UTS #46 requires.
// Where they differ the server refuses the value (bad_request), so a device
// running ada can send one of these and get an explicit "can't check", never
// a no-match. Each entry is asserted to fail closed by test/intel/hostname.test.ts.
const KNOWN_REFERENCE_DISAGREEMENTS = new Map([
  ['bidi-rtl-label-starting-digit', 'RFC 5893 rule 1: a label in a Bidi domain must start with L, R or AL'],
  ['bidi-rtl-label-starting-hyphen', 'RFC 5893 rule 1: a label in a Bidi domain must start with L, R or AL'],
  ['bidi-ltr-label-ending-rtl', 'RFC 5893 rule 5: an LTR label may not contain R or AL'],
  ['bidi-ltr-label-starting-digit', 'RFC 5893 rule 1, applied to every label of a Bidi domain'],
]);
const idnaReferenceVectors = idnaCases.map(([id, domain]) => {
  const ada = runtime(domain);
  const tr46Result = reference(domain);
  const agree = ada === tr46Result;
  if (agree === KNOWN_REFERENCE_DISAGREEMENTS.has(id)) {
    throw new Error(`ada/tr46 agreement on ${id} changed: ada=${ada} tr46=${tr46Result}`);
  }
  const entry = { id, domain, ada, tr46: tr46Result, agree };
  if (!agree) {
    entry.disagreement = KNOWN_REFERENCE_DISAGREEMENTS.get(id);
    // What the server does with the A-label a device running ada would send.
    entry.serverOnAdaOutput = ada === null ? null : server(ada);
  }
  return entry;
});

const contract = {
  $comment: [
    'Feature 005 shared hostname vectors. CONTRACT, not test code.',
    'Expected values were COMPUTED from the server reference — the WHATWG URL',
    'parser (ada, as bundled in Node; nontransitional UTS-46) and the server\'s',
    'vendored Public Suffix List, including its private section — not written by hand.',
    'BOTH the Flutter client (ada via FFI) and the server (Node and workerd) MUST pass',
    'every vector. A changed expectation is a contract change and needs review.',
    'v2.1 (2026-11-25): the server also requires every value to be its own domain-to-ASCII',
    'under tr46 (an independent UTS #46 implementation), so a runtime URL that accepts an',
    'invalid A-label cannot widen what the server accepts (security review S30).',
  ],
  contractVersion: 'hostname-vectors-2.1',
  referenceRuntime: `node ${process.version} (WHATWG URL)`,
  referenceAdaVersion: process.versions.ada,
  referenceTr46Version: TR46_VERSION,
  publicSuffixListVersion: PUBLIC_SUFFIX_LIST_VERSION,
  rules: {
    client: [
      'Leading and trailing C0 controls and spaces are stripped first, as WHATWG does.',
      'Only http and https links are considered. A leading `scheme:` counts as a scheme when `//` follows or the scheme has no dot; any scheme other than http/https is unsupported_scheme and nothing is sent.',
      'A link without a scheme is parsed as https (so `host:port/path` is a host with a port).',
      'The hostname is the WHATWG-canonical host: lowercase, IDNA A-labels (nontransitional UTS-46), percent-decoded.',
      'An IPv4 or IPv6 host is ip_literal: decided on the device, nothing sent.',
      'Userinfo, port, path, query and fragment are discarded and never transmitted.',
      'Exactly one trailing dot is removed. All subdomains are preserved; the host is never reduced to its registrable domain.',
      'An empty label, a label over 63 characters, a host over 253 characters, or anything the WHATWG parser rejects is malformed; nothing is sent.',
      'If the device cannot run the reference parser, the link is not_processable; nothing is sent.',
    ],
    server: [
      'The hostname field must be a string of 1-255 characters equal to its own WHATWG canonical form, with no trailing dot; otherwise 400 bad_request.',
      'Any scheme, path, query, fragment, userinfo, port, percent-escape or whitespace is bad_request.',
      'An IPv4 or IPv6 literal is unsupported: ip_literal (defence in depth; a correct client never sends one).',
      'The value must equal its own domain-to-ASCII under tr46 with the URL Standard options (CheckHyphens=false, CheckBidi=true, CheckJoiners=true, UseSTD3ASCIIRules=false, nontransitional, VerifyDnsLength=false); otherwise bad_request. Any xn-- label that does not decode to a valid, non-ASCII, NFC label fails here.',
      'An empty label, a label over 63 characters or a host over 253 characters is bad_request.',
      'A label outside letters-digits-hyphen form is unsupported: non_ldh_label.',
      'A host whose suffix is not listed in the PSL is unsupported: no_listed_public_suffix.',
      'A host that is itself a public suffix (ICANN or private section) is unsupported: is_public_suffix.',
      'Otherwise accepted, with its registrable domain.',
      'unsupported and bad_request are never reported as a no-match.',
    ],
  },
  clientVectors,
  serverOnlyVectors: serverOnly,
  idnaReferenceVectors,
};

writeFileSync(outPath, `${JSON.stringify(contract, null, 2)}\n`, 'utf8');
console.log(`wrote ${clientVectors.length} client + ${serverOnly.length} server-only + ${idnaReferenceVectors.length} IDNA reference vectors; ada ${process.versions.ada}; tr46 ${TR46_VERSION}; PSL ${PUBLIC_SUFFIX_LIST_VERSION}`);
