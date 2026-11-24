// Canonicalisation: turning a string someone pasted into facts you can reason
// about.
//
// WHY THIS IS SERVER-SIDE AND WHY IT USES THE WHATWG PARSER
// ---------------------------------------------------------
// Measured against the shipped Flutter client (specs/003-url-verification/
// research.md §1), Dart's `Uri` disagrees with every browser on exactly the
// inputs an attacker chooses:
//
//   https://user:pass@evil.com@bank.co.il/   Dart: parse error → URL dropped
//                                            WHATWG: host = bank.co.il
//   https://аррӏе.com/login (Cyrillic)       Dart: %D0%B0%D1%80… (percent-
//                                            encoded UTF-8, never punycode)
//                                            WHATWG: xn--80ak6aa92e.com
//   http://0x7f.0.0.1/                       WHATWG: 127.0.0.1
//
// Any decision taken on the raw string is taken before the string means what
// it will mean. So canonicalisation happens exactly once, here, with the same
// parser a browser would use — and the client's job shrinks to display.
//
// PRIVACY (NFR-06, NFR-07): the returned shape deliberately carries no path,
// query or fragment. Those are where one-time codes, session tokens and
// identifiers live. Shape, length and presence are enough for every structural
// rule in M1, so the rest never leaves this function.
//
// Zero network: `new URL()` parses, it does not resolve.

import {
  hasListedSuffix,
  publicSuffixOf,
  registrableDomainOf,
} from './psl.ts';

/// The form of the host component.
export type HostType = 'domain' | 'ipv4' | 'ipv6';

/// Everything the structural rules are allowed to know about one URL.
export interface NormalisedUrl {
  /// Always `http` or `https`; anything else is rejected before this point.
  readonly scheme: 'http' | 'https';
  /// Lowercase ASCII host, punycode for internationalised names. For IPv6
  /// this keeps the brackets, as the URL standard does.
  readonly host: string;
  readonly hostType: HostType;
  /// Public suffix, or `null` for IP literals and malformed hosts.
  readonly publicSuffix: string | null;
  /// Public suffix plus one label, or `null` when the host IS a public suffix.
  readonly registrableDomain: string | null;
  /// False when the suffix only matched the Public Suffix List's implicit
  /// `*` rule, i.e. the TLD is not actually listed.
  readonly suffixListed: boolean;
  /// Labels left of the registrable domain, outermost first.
  readonly subdomainLabels: readonly string[];
  /// Explicit non-default port, else `null`.
  readonly port: number | null;
  readonly hasUserinfo: boolean;
  /// Whether the userinfo itself contains something shaped like a hostname —
  /// the `https://real.bank.co.il@attacker.example/` trick.
  readonly userinfoHasHostShape: boolean;
  /// Host labels already in punycode form.
  readonly punycodeLabels: readonly string[];
  /// Structure of the path, never its content.
  readonly pathSegmentCount: number;
  readonly pathLength: number;
  readonly hasQuery: boolean;
  readonly hasFragment: boolean;
  /// Whether the path contains something shaped like a hostname, as in
  /// `https://evil.example/bankleumi.co.il/login`. Computed here, where the
  /// path is in scope, so the path itself never leaves this function.
  readonly pathHasHostShape: boolean;
}

/// Why canonicalisation did not produce a URL. Never silently dropped.
export type NormaliseFailure =
  /// No parser accepted the candidate.
  | 'parse_failed'
  /// Parsed, but the scheme is not http(s) — `javascript:`, `data:`, …
  | 'unsupported_scheme';

export type NormaliseResult =
  | { readonly ok: true; readonly url: NormalisedUrl }
  | {
      readonly ok: false;
      readonly reason: NormaliseFailure;
      /// The scheme that was found, when one was, for the evidence `basis`.
      readonly scheme: string | null;
    };

const IPV4 = /^\d{1,3}(?:\.\d{1,3}){3}$/;

/// Canonicalises [candidate] into [NormalisedUrl], or explains why not.
export function normaliseUrl(candidate: string): NormaliseResult {
  let parsed: URL;
  try {
    parsed = new URL(candidate);
  } catch {
    // Reached by, among others, a host carrying bidirectional control
    // characters: the URL standard forbids them in a host, so the parser
    // throws where Dart's `Uri` quietly percent-encodes them. The caller
    // turns this into evidence rather than a dropped URL.
    return { ok: false, reason: 'parse_failed', scheme: schemeOf(candidate) };
  }

  const scheme = parsed.protocol.replace(/:$/, '').toLowerCase();
  if (scheme !== 'http' && scheme !== 'https') {
    return { ok: false, reason: 'unsupported_scheme', scheme };
  }

  const host = parsed.hostname.toLowerCase();
  const hostType = classifyHost(host);
  const isDomain = hostType === 'domain';

  const publicSuffix = isDomain ? publicSuffixOf(host) : null;
  const registrableDomain = isDomain ? registrableDomainOf(host) : null;
  const subdomainLabels =
    registrableDomain === null
      ? []
      : host
          .slice(0, Math.max(0, host.length - registrableDomain.length - 1))
          .split('.')
          .filter((label) => label !== '');

  const userinfo = decodeIfPossible(parsed.username) +
    (parsed.password === '' ? '' : `:${decodeIfPossible(parsed.password)}`);

  return {
    ok: true,
    url: {
      scheme,
      host,
      hostType,
      publicSuffix,
      registrableDomain,
      suffixListed: isDomain && hasListedSuffix(host),
      subdomainLabels,
      port: parsed.port === '' ? null : Number(parsed.port),
      hasUserinfo: parsed.username !== '' || parsed.password !== '',
      userinfoHasHostShape: looksHostShaped(userinfo),
      punycodeLabels: host.split('.').filter((l) => l.startsWith('xn--')),
      pathSegmentCount: parsed.pathname
        .split('/')
        .filter((segment) => segment !== '').length,
      pathLength: parsed.pathname.length,
      hasQuery: parsed.search !== '',
      hasFragment: parsed.hash !== '',
      pathHasHostShape: HOST_SHAPE.test(decodeIfPossible(parsed.pathname)),
    },
  };
}

function classifyHost(host: string): HostType {
  if (host.startsWith('[')) {
    return 'ipv6';
  }
  // The WHATWG parser normalises every legal IPv4 spelling — `0x7f.0.0.1`,
  // `2130706433`, `127.1` — to dotted decimal, so this test sees the real
  // address rather than the one that was typed.
  return IPV4.test(host) ? 'ipv4' : 'domain';
}

/// Percent-decodes when the input is decodable, else returns it unchanged.
///
/// Userinfo arrives percent-encoded (`user:pass%40evil.com`), and the whole
/// point of inspecting it is to see the `@` the encoding hides.
function decodeIfPossible(value: string): string {
  try {
    return decodeURIComponent(value);
  } catch {
    return value;
  }
}

const HOST_SHAPE = /[a-z0-9][a-z0-9-]*\.[a-z]{2,}/i;

function looksHostShaped(value: string): boolean {
  return value.includes('@') || HOST_SHAPE.test(value);
}

function schemeOf(candidate: string): string | null {
  const match = /^([a-z][a-z0-9+.\-]*):/i.exec(candidate);
  return match?.[1]?.toLowerCase() ?? null;
}
