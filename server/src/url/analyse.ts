// The M1 engine: message text in, traceable structural evidence out.
//
// WHAT THIS DOES NOT DO, ON PURPOSE
// ---------------------------------
//  - **No risk score.** Mapping evidence onto the four PRD risk levels needs a
//    calibrated, tested rule set that does not exist yet. Inventing one here
//    would bake in exactly the guesses this feature exists to remove.
//  - **No safety claim.** Nothing produces `verified_malicious` (no feed is
//    integrated) and nothing produces `attribution` (no brand registry yet).
//    A URL with no suspicious indicators gets `unknown`, not "clean".
//  - **No network.** Not a fetch, not a DNS lookup, not a feed. The engine is
//    a pure function of its input and its vendored data files.
//  - **No judgement about unfamiliarity.** Being shortened, punycode, newly
//    seen, or carrying a random-looking identifier produces an `observation`
//    at most. None of those is a phishing signal on its own, and the corpus
//    has negative tests that fail if one ever becomes one.

import { MAX_URLS_PER_MESSAGE, extractCandidates } from './extract.ts';
import {
  SHORTENER_DOMAINS,
  SHORTENER_LIST_VERSION,
} from './data/url_shorteners.ts';
import {
  PUBLIC_SUFFIX_LIST_VERSION,
  hasListedSuffix,
  publicSuffixOf,
} from './psl.ts';
import { STRUCTURAL_RULES_VERSION, structural } from './evidence.ts';
import type { UrlEvidence } from './evidence.ts';
import { normaliseUrl } from './normalise.ts';
import type { NormalisedUrl } from './normalise.ts';
import { hasNonAscii, mixedScriptLabels } from './script.ts';
import { brandEvidence } from './brand.ts';
import type { BrandMatchOptions } from './brand.ts';
import { ilZoneEvidence } from './il_zones.ts';

/// Version of the engine as a whole, for corpus results and later A/B of rule
/// changes.
export const URL_ENGINE_VERSION = 'url-engine-m1';

/// Subdomain depth at which the engine bothers to record the fact. Depth is an
/// observation at any value; below this it is not even interesting.
const NOTABLE_SUBDOMAIN_DEPTH = 3;

/// What the engine concluded about one URL in the message.
export interface UrlAnalysis {
  /// Position among the URLs found, in discovery order.
  readonly index: number;
  /// Canonical host, or `null` when the candidate did not parse.
  readonly host: string | null;
  /// Public suffix plus one label, or `null`.
  readonly registrableDomain: string | null;
  readonly publicSuffix: string | null;
  /// `http`, `https`, the rejected scheme, or `null` if none was found.
  readonly scheme: string | null;
  /// False when the engine had to assume `https://`.
  readonly hadExplicitScheme: boolean;
  /// Only set for candidates that failed to parse, so a developer can see what
  /// arrived. Query and fragment are removed and the rest is truncated, since
  /// an unparsed string may still carry a token (NFR-07).
  readonly unparsedSample: string | null;
  readonly evidence: readonly UrlEvidence[];
}

/// The engine's result for one message.
export interface MessageUrlAnalysis {
  readonly urls: readonly UrlAnalysis[];
  /// Evidence about the message rather than about any single URL.
  readonly messageEvidence: readonly UrlEvidence[];
  readonly engineVersion: string;
}

/// Options for one analysis run.
///
/// Additive and entirely optional, so every existing caller of
/// `analyseUrlsInText(text)` keeps working unchanged (M1 contract).
export type UrlEngineOptions = BrandMatchOptions;

/// Extracts and analyses every URL in [text]. Pure; no I/O of any kind.
export function analyseUrlsInText(
  text: string,
  options: UrlEngineOptions = {},
): MessageUrlAnalysis {
  const { candidates, truncated } = extractCandidates(text);
  const urls: UrlAnalysis[] = [];

  for (const candidate of candidates) {
    const result = normaliseUrl(candidate.text);
    const evidence: UrlEvidence[] = [];

    if (candidate.containsBidiControls) {
      evidence.push(
        structural(
          'suspicious_indicator',
          'bidi_control_in_url',
          'the link contains bidirectional control characters, which reorder ' +
            'how it is displayed without changing where it leads',
        ),
      );
    }

    if (!result.ok) {
      if (result.reason === 'unsupported_scheme') {
        evidence.push(
          structural(
            'limitation',
            'unsupported_scheme',
            `scheme "${result.scheme ?? 'unknown'}" is not http or https, so ` +
              'this engine does not analyse it',
          ),
        );
      } else {
        evidence.push(
          structural(
            'limitation',
            'url_parse_failed',
            'no URL parser accepted this string, so its destination cannot be ' +
              'determined; it is reported rather than discarded',
          ),
        );
      }
      urls.push({
        index: candidate.index,
        host: null,
        registrableDomain: null,
        publicSuffix: null,
        scheme: result.scheme,
        hadExplicitScheme: candidate.hadExplicitScheme,
        unparsedSample: sampleOf(candidate.text),
        evidence: withAbsence(evidence),
      });
      continue;
    }

    const url = result.url;

    // A bare hostname whose suffix is not actually in the Public Suffix List
    // is prose, not a link: `ver.2.0`, `ת.ד.`, `report.pdf`. Dropping it here
    // is the one deliberate exception to "never discard", and the corpus pins
    // the boundary in both directions.
    if (!candidate.hadExplicitScheme && !url.suffixListed) {
      continue;
    }

    evidence.push(...evidenceFor(url, candidate.rawHostRegion, options));

    urls.push({
      index: candidate.index,
      host: url.host,
      registrableDomain: url.registrableDomain,
      publicSuffix: url.publicSuffix,
      scheme: url.scheme,
      hadExplicitScheme: candidate.hadExplicitScheme,
      unparsedSample: null,
      evidence: withAbsence(evidence),
    });
  }

  const messageEvidence: UrlEvidence[] = [];
  if (truncated) {
    messageEvidence.push(
      structural(
        'limitation',
        'too_many_urls',
        `the message contains more than ${MAX_URLS_PER_MESSAGE} links; only ` +
          'the first were examined',
      ),
    );
  }

  return {
    urls: reindex(urls),
    messageEvidence,
    engineVersion: URL_ENGINE_VERSION,
  };
}

function evidenceFor(
  url: NormalisedUrl,
  rawHostRegion: string,
  options: UrlEngineOptions,
): readonly UrlEvidence[] {
  const evidence: UrlEvidence[] = [];

  if (url.hasUserinfo) {
    evidence.push(
      structural(
        'suspicious_indicator',
        'userinfo_present',
        `the link carries credentials before the host, so the part shown ` +
          `first is not the site it opens; the host is ${url.host}`,
      ),
    );
    if (url.userinfoHasHostShape) {
      evidence.push(
        structural(
          'suspicious_indicator',
          'userinfo_hostlike',
          'the text before the "@" is shaped like a hostname, which is how a ' +
            'link is made to read as one site while opening another',
        ),
      );
    }
  }

  if (url.hostType !== 'domain') {
    evidence.push(
      structural(
        'suspicious_indicator',
        'raw_ip_host',
        `the link points at the address ${url.host} rather than a name, so no ` +
          'registered owner can be looked up',
      ),
    );
  }

  const mixed = mixedScriptLabels(rawHostRegion);
  if (mixed.length > 0) {
    const first = mixed[0];
    if (first !== undefined) {
      evidence.push(
        structural(
          'suspicious_indicator',
          'mixed_script_label',
          `the host part "${first.label}" mixes ${first.scripts.join(' and ')} ` +
            'characters in one word, which can make two different names look ' +
            'identical',
        ),
      );
    }
  }

  const embedded = embeddedDomainIn(url.subdomainLabels);
  if (embedded !== null) {
    evidence.push({
      kind: 'suspicious_indicator',
      code: 'embedded_domain_in_subdomain',
      source: 'public_suffix_list',
      sourceVersion: PUBLIC_SUFFIX_LIST_VERSION,
      basis:
        `"${embedded}" appears inside the subdomain, but the registered ` +
        `domain is ${url.registrableDomain ?? url.host} — the recognisable ` +
        'name is not the one that was registered. CDN, reverse-proxy and ' +
        'hosting-platform addresses look the same way, so this is a reason ' +
        'to look, not a conclusion',
    });
  }

  if (url.punycodeLabels.length > 0) {
    evidence.push({
      kind: 'observation',
      code: 'punycode_host',
      source: 'whatwg_url',
      sourceVersion: STRUCTURAL_RULES_VERSION,
      basis:
        `the host uses the international-domain encoding ` +
        `(${url.punycodeLabels.join(', ')}); many legitimate sites do`,
    });
  } else if (hasNonAscii(rawHostRegion)) {
    evidence.push({
      kind: 'observation',
      code: 'idn_host',
      source: 'whatwg_url',
      sourceVersion: STRUCTURAL_RULES_VERSION,
      basis:
        `the host was written with non-ASCII characters and normalises to ` +
        `"${url.host}"; internationalised names are normal, but the written ` +
        'form and the contacted form are not the same string',
    });
  }

  if (url.hostType === 'domain' && !url.suffixListed) {
    evidence.push({
      kind: 'limitation',
      code: 'public_suffix_unknown',
      source: 'public_suffix_list',
      sourceVersion: PUBLIC_SUFFIX_LIST_VERSION,
      basis:
        `"${url.publicSuffix ?? ''}" is not a listed public suffix, so which ` +
        'part of the name was registered cannot be determined',
    });
  }

  if (
    url.registrableDomain !== null &&
    SHORTENER_DOMAINS.has(url.registrableDomain)
  ) {
    evidence.push({
      kind: 'observation',
      code: 'shortened_link',
      source: 'shortener_list',
      sourceVersion: SHORTENER_LIST_VERSION,
      basis: `${url.registrableDomain} is a link-shortening service`,
    });
    evidence.push({
      kind: 'limitation',
      code: 'destination_not_visible',
      source: 'shortener_list',
      sourceVersion: SHORTENER_LIST_VERSION,
      basis:
        'a shortened link hides where it leads, and this check never opens a ' +
        'link to find out',
    });
  }

  if (url.scheme === 'http') {
    evidence.push(
      structural(
        'observation',
        'insecure_scheme',
        'the link uses http rather than https',
      ),
    );
  }

  if (url.port !== null) {
    evidence.push(
      structural(
        'observation',
        'non_default_port',
        `the link specifies port ${url.port}`,
      ),
    );
  }

  if (url.subdomainLabels.length >= NOTABLE_SUBDOMAIN_DEPTH) {
    evidence.push(
      structural(
        'observation',
        'subdomain_depth',
        `${url.subdomainLabels.length} name parts sit to the left of ` +
          `${url.registrableDomain ?? url.host}; depth alone means nothing`,
      ),
    );
  }

  if (url.pathHasHostShape) {
    evidence.push(
      structural(
        'observation',
        'hostlike_string_in_path',
        'something shaped like a site name appears after the first "/", where ' +
          'it is part of the page address rather than the site being opened',
      ),
    );
  }

  // M2: Israeli zone policy, then the brand registry. Both are additive and
  // neither can produce a verdict — the strongest positive is `attribution`
  // (ownership, not safety) and the strongest negative a
  // `suspicious_indicator` (worth looking at, not a conclusion).
  evidence.push(
    ...ilZoneEvidence(url.publicSuffix, url.registrableDomain, rawHostRegion),
  );
  evidence.push(...brandEvidence(url, rawHostRegion, options));

  return evidence;
}

/// A full domain name hiding inside the subdomain labels, or `null`.
///
/// `bank.co.il.evil.ru` has subdomains `[bank, co, il]`, and `co.il` is a
/// listed public suffix, so `bank.co.il` is a complete domain name sitting
/// where a reader will mistake it for the site. Decided entirely from the
/// Public Suffix List — no brand list is involved, which is what lets this
/// ship in M1.
function embeddedDomainIn(subdomainLabels: readonly string[]): string | null {
  for (let start = 0; start < subdomainLabels.length; start += 1) {
    for (let end = start + 2; end <= subdomainLabels.length; end += 1) {
      const run = subdomainLabels.slice(start, end).join('.');
      const suffix = publicSuffixOf(run);
      // `run` must be suffix + at least one label, and the suffix must be a
      // real listed one — otherwise the implicit `*` rule makes every pair of
      // labels look like a domain.
      if (suffix !== null && suffix !== run && hasListedSuffix(run)) {
        return run;
      }
    }
  }
  return null;
}

/// Adds the explicit "nothing found" item when no indicator fired.
///
/// An empty list reads as "clean" to whoever sees it next. Absence of evidence
/// is recorded as absence of evidence.
function withAbsence(evidence: readonly UrlEvidence[]): readonly UrlEvidence[] {
  const hasFinding = evidence.some(
    (item) =>
      item.kind === 'suspicious_indicator' ||
      item.kind === 'verified_malicious',
  );
  if (hasFinding) {
    return evidence;
  }
  return [
    ...evidence,
    structural(
      'unknown',
      'no_evidence_found',
      'no suspicious structure was found. This is not a statement that the ' +
        'link is safe: no reputation source was consulted and the link was ' +
        'never opened',
    ),
  ];
}

/// Renumbers after prose candidates were dropped, so indices stay contiguous.
function reindex(urls: readonly UrlAnalysis[]): readonly UrlAnalysis[] {
  return urls.map((url, index) => ({ ...url, index }));
}

const SAMPLE_LIMIT = 60;

/// Marker left where userinfo was removed. Deliberately not a valid userinfo
/// string, so it can never be mistaken for the real one, and greppable.
const USERINFO_REDACTED = '[userinfo-removed]';

/// A short, secret-free excerpt of a candidate that failed to parse.
///
/// PRIVACY (NFR-06, NFR-07): only the scheme and the HOST survive. Two
/// earlier versions each leaked:
///
///  1. Stripping just the query and fragment let a path segment through, and
///     a path segment is exactly where a reset token lives
///     (`https://ba‮nk.example/reset/TOKEN`).
///  2. Keeping the whole authority let *userinfo* through, and userinfo is
///     `user:password@` — a literal credential
///     (`https://alice:SECRET@bank‮moc.li‬/x` fails to parse, so it
///     reaches this function). Everything before the last `@` of the
///     authority is now replaced with a marker: the structural fact that
///     credentials were present is kept, their content is not. The parsed
///     path reports the same fact as `userinfo_present` evidence.
///
/// A candidate with no `://` (`javascript:…`, `mailto:alice@example.com`)
/// keeps its scheme and nothing else, since everything after the colon is
/// attacker-chosen payload or, for `mailto:`, an address.
function sampleOf(candidate: string): string {
  const schemeEnd = candidate.indexOf('://');
  if (schemeEnd === -1) {
    const colon = candidate.indexOf(':');
    return colon === -1 ? truncate(candidate) : `${candidate.slice(0, colon + 1)}…`;
  }
  const authorityStart = schemeEnd + 3;
  const rest = candidate.slice(authorityStart);
  const cut = rest.search(/[/?#]/);
  const authority = cut === -1 ? rest : rest.slice(0, cut);
  // The URL syntax puts userinfo before the LAST `@` of the authority, which
  // is also how the WHATWG parser reads `a:p@evil.example@real.example`.
  const lastAt = authority.lastIndexOf('@');
  const safeAuthority =
    lastAt === -1
      ? authority
      : `${USERINFO_REDACTED}@${authority.slice(lastAt + 1)}`;
  return truncate(candidate.slice(0, authorityStart) + safeAuthority);
}

function truncate(value: string): string {
  return value.length <= SAMPLE_LIMIT
    ? value
    : `${value.slice(0, SAMPLE_LIMIT)}…`;
}
