// Public Suffix List lookups: which part of a hostname someone actually
// registered.
//
// WHY THIS MATTERS MORE THAN IT LOOKS
// -----------------------------------
// Nearly every "deceptive subdomain" attack is a statement about the
// registrable domain. `bank.co.il.evil.ru` contains `bank.co.il` and belongs
// to whoever registered `evil.ru`. Deciding that by counting dots is wrong in
// both directions: `co.il` is not a registrable domain, and `example.com` has
// one fewer label than `example.co.il`. The Public Suffix List is the only
// correct answer, and it is why the engine can make this call offline.
//
// The algorithm is the one specified at https://publicsuffix.org/list/:
// exception rules win, then the longest matching rule, then the implicit `*`.
//
// Zero network: the list is vendored and compiled into `psl_rules.ts`.

import { PSL_RULES, PSL_VERSION } from './data/psl_rules.ts';

/// The vendored list's own version marker, reported as `sourceVersion`.
export const PUBLIC_SUFFIX_LIST_VERSION = PSL_VERSION;

/// A dotted-decimal address, or anything else whose last label is numeric —
/// no public suffix is numeric, so this can never reject a real hostname.
const IP_LITERAL = /^\d{1,3}(?:\.\d{1,3}){3}$|\.\d+$/;

interface RuleTables {
  readonly normal: ReadonlySet<string>;
  readonly wildcard: ReadonlySet<string>;
  readonly exception: ReadonlySet<string>;
}

/// Built once per isolate. Splitting the packed string and filling three Sets
/// is the whole cold-start cost of the list (see scripts/bench_url.mjs).
const tables: RuleTables = buildTables();

function buildTables(): RuleTables {
  const normal = new Set<string>();
  const wildcard = new Set<string>();
  const exception = new Set<string>();

  for (const rule of PSL_RULES.split('\n')) {
    if (rule === '') {
      continue;
    }
    if (rule.startsWith('!')) {
      // `!www.ck` — the exception's own domain IS registrable.
      exception.add(rule.slice(1));
    } else if (rule.startsWith('*.')) {
      // `*.ck` — any single label under `ck` is itself a public suffix.
      wildcard.add(rule.slice(2));
    } else {
      normal.add(rule);
    }
  }

  return { normal, wildcard, exception };
}

/// The public suffix of [host], or `null` when it has none.
///
/// [host] must already be lowercase ASCII (punycode for internationalised
/// names) — i.e. the output of the WHATWG URL parser, not raw user text.
/// Returns `null` for an empty host, a leading-dot host, or an IP literal.
export function publicSuffixOf(host: string): string | null {
  if (host === '' || host.startsWith('.') || host.includes(':')) {
    return null;
  }
  // An address is not a name: `192.0.2.10` has no registrable domain, and
  // without this the implicit `*` rule would happily report `2.10`.
  if (IP_LITERAL.test(host)) {
    return null;
  }
  const labels = host.split('.');
  if (labels.some((label) => label === '')) {
    // An empty label means a leading, trailing or doubled dot: not a hostname.
    return null;
  }

  // Exception rules take priority over everything else. `!city.kawasaki.jp`
  // means `city.kawasaki.jp` is registrable, so the suffix is `kawasaki.jp`.
  for (let i = 0; i < labels.length; i += 1) {
    const candidate = labels.slice(i).join('.');
    if (tables.exception.has(candidate)) {
      return labels.slice(i + 1).join('.');
    }
  }

  // Longest matching rule wins, so walk from the left (longest candidate).
  for (let i = 0; i < labels.length; i += 1) {
    const candidate = labels.slice(i).join('.');
    if (tables.normal.has(candidate)) {
      return candidate;
    }
    // A wildcard rule `*.ck` matches `anything.ck`: the parent must be the
    // wildcard's base and there must be a label to its left.
    const parent = labels.slice(i + 1).join('.');
    if (parent !== '' && tables.wildcard.has(parent)) {
      return candidate;
    }
  }

  // The implicit `*` rule: an unlisted TLD is itself the public suffix.
  const last = labels[labels.length - 1];
  return last === undefined ? null : last;
}

/// The registrable domain of [host] — the public suffix plus one label — or
/// `null` when [host] IS a public suffix, or has no label to its left.
///
/// Examples: `www.example.co.il` → `example.co.il`; `co.il` → `null`;
/// `b.example.example` → `example.example` (unlisted TLD, implicit `*`).
export function registrableDomainOf(host: string): string | null {
  const suffix = publicSuffixOf(host);
  if (suffix === null) {
    return null;
  }
  if (host === suffix) {
    return null;
  }
  const suffixLabelCount = suffix.split('.').length;
  const labels = host.split('.');
  if (labels.length <= suffixLabelCount) {
    return null;
  }
  return labels.slice(labels.length - suffixLabelCount - 1).join('.');
}

/// Whether [host]'s suffix is actually listed, as opposed to having fallen
/// through to the implicit `*` rule.
///
/// The difference matters: `example.invalidtld` yields a registrable domain
/// under the implicit rule, but the list does not recognise its suffix, and a
/// finding derived from it deserves the `public_suffix_unknown` limitation
/// rather than silent confidence.
export function hasListedSuffix(host: string): boolean {
  const suffix = publicSuffixOf(host);
  if (suffix === null) {
    return false;
  }
  if (tables.normal.has(suffix)) {
    return true;
  }
  const labels = suffix.split('.');
  const parent = labels.slice(1).join('.');
  return parent !== '' && tables.wildcard.has(parent);
}
