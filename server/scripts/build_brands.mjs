// Generates `src/url/data/brands/brand_registry.ts` from brands.source.json.
//
// WHY THE BUILD VALIDATES RATHER THAN TRANSCRIBES
// -----------------------------------------------
// M1's data was one vendored file whose correctness is self-evident from its
// own test vectors. This registry is different: it holds CLAIMS ABOUT WHO OWNS
// WHAT, and a wrong claim does not produce a failing test — it produces a
// confident, sourced, false accusation against a real company, or tells a real
// bank's customers that the real site is a fake.
//
// So the data is checked here, and a violation BREAKS THE BUILD rather than
// surfacing later as a wrong finding. The checks exist because real sources
// really do contain these faults: the Bank of Israel's own open-data record
// for Mizrahi Tefahot is the truncated string `http://www.mizrahi-tefahot`,
// with no public suffix at all. An authoritative publisher is not a correct
// publisher.
//
// Run: npm run build:brands
// `test/url/brand_registry.test.ts` fails if the output is stale.

import { createHash } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { hasListedSuffix, registrableDomainOf } from '../src/url/psl.ts';

const here = dirname(fileURLToPath(import.meta.url));
const dataDir = join(here, '..', 'src', 'url', 'data', 'brands');
const source = join(dataDir, 'brands.source.json');
const target = join(dataDir, 'brand_registry.ts');

/// Minimum distinct PUBLISHERS — not publications — for a domain to be usable
/// for attribution or to anchor an impersonation finding.
///
/// The owner's rule is "two genuinely independent evidence sources", and the
/// word that does the work is *independent*. Two publications of one
/// institution are not independent corroboration: they can repeat the same
/// internal record, inherit the same error, and go stale together. Ours
/// demonstrably disagree with each other, which is evidence of a shared
/// upstream rather than of two observations.
///
/// So independence is counted over `publisherId`, and a domain named by both
/// Bank of Israel publications still has exactly ONE independent publisher.
export const REQUIRED_PUBLISHERS = 2;

/// Distinct THIRD-PARTY publishers a domain needs, on top of the count above.
///
/// Gate 1b. An organisation's own statement about its own domain is
/// self-attestation, however formally it is filed. A statutory securities
/// filing is far stronger than a claim on a web page — it is signed, dated,
/// and carries liability — but it is still the company speaking about itself,
/// and the "no circular evidence" rule exists for that reason. So a company's
/// own filings may CORROBORATE a third party; they may never be the only
/// voices. One is enough: paired with a first-party filing it gives two
/// institutions whose errors are independent, which is what the gate is for.
export const REQUIRED_THIRD_PARTY_PUBLISHERS = 1;

/// How old a dated evidence item may be before the build warns.
///
/// This WARNS rather than failing. Whether a sixteen-year-old filing still
/// supports a claim about today is exactly the judgement the human-review gate
/// exists to make, and blocking it here would make that call on the reviewer's
/// behalf. Surfacing the age gives them the fact instead.
export const EVIDENCE_WARN_AFTER_YEARS = 5;

const ATTESTATIONS = new Set(['first_party', 'third_party']);

/// Words that identify no particular organisation. A token here can never be
/// a `distinctiveToken`, because matching on it would flag unrelated sites:
/// alias "post" would match postman.com and postgresql.org.
///
/// Enforced by the build, not by reviewer discipline, because this is exactly
/// the kind of mistake that looks reasonable in a pull request.
export const GENERIC_TOKENS = new Set([
  'bank', 'banking', 'post', 'postal', 'mail', 'email', 'secure', 'security',
  'login', 'signin', 'account', 'verify', 'israel', 'israeli', 'pay',
  'payment', 'card', 'cards', 'credit', 'service', 'services', 'support',
  'app', 'apps', 'my', 'online', 'web', 'site', 'portal', 'home', 'info',
  'customer', 'client', 'update', 'confirm', 'delivery', 'shipping', 'parcel',
  'track', 'tracking', 'gov', 'government', 'digital', 'finance', 'financial',
]);

const ISO_DATE = /^\d{4}-\d{2}-\d{2}$/;

/// Whole years from [from] to [to], both ISO dates. Used only to decide
/// whether to warn, so day-level precision is irrelevant.
function yearsBetween(from, to) {
  const days = (Date.parse(`${to}T00:00:00Z`) - Date.parse(`${from}T00:00:00Z`))
    / 86_400_000;
  return Math.floor(days / 365.2425);
}

/** Validates and normalises the reviewed source file. */
export function buildRegistry(raw, { today } = {}) {
  const problems = [];
  const warnings = [];
  const fail = (message) => problems.push(message);
  const warn = (message) => warnings.push(message);

  if (typeof raw.registryVersion !== 'string' || raw.registryVersion === '') {
    fail('registryVersion is missing');
  }
  // `$comment`-prefixed keys are prose for the reviewer, not sources.
  const declaredSources = Object.fromEntries(
    Object.entries(raw.sources ?? {}).filter(([id]) => !id.startsWith('$')),
  );
  const sourceIds = new Set(Object.keys(declaredSources));
  if (sourceIds.size === 0) {
    fail('no sources are declared');
  }
  for (const [id, source] of Object.entries(declaredSources)) {
    // Without a publisher identity there is no way to tell corroboration
    // from repetition, so this is required rather than optional.
    if (typeof source.publisherId !== 'string' || source.publisherId === '') {
      fail(`source "${id}" declares no publisherId`);
    }
    // And without knowing whether the publisher is the subject of the claim,
    // there is no way to tell corroboration from self-attestation.
    if (!ATTESTATIONS.has(source.attestation)) {
      fail(
        `source "${id}" must declare attestation "first_party" or ` +
          `"third_party", got ${JSON.stringify(source.attestation)} — ` +
          `whether the publisher is the subject of its own claim decides ` +
          `whether it can corroborate on its own`,
      );
    }
    if (
      source.publishedOn !== undefined &&
      !ISO_DATE.test(source.publishedOn)
    ) {
      fail(`source "${id}" has a publishedOn that is not an ISO date`);
    }
  }

  const brands = [];
  const seenIds = new Set();
  const domainOwner = new Map();

  for (const entry of raw.brands ?? []) {
    const id = entry.id;
    if (typeof id !== 'string' || !/^[a-z0-9-]+$/.test(id)) {
      fail(`brand id is missing or not kebab-case: ${JSON.stringify(id)}`);
      continue;
    }
    if (seenIds.has(id)) {
      fail(`duplicate brand id: ${id}`);
      continue;
    }
    seenIds.add(id);

    if (typeof entry.sector !== 'string' || entry.sector === '') {
      fail(`${id}: sector is missing`);
    }
    if (typeof entry.displayName?.en !== 'string' || entry.displayName.en === '') {
      fail(`${id}: displayName.en is missing`);
    }

    // Governance gate. A record is authoritative only when a named human
    // inspected its evidence and said so. The build will not accept an
    // approval that lacks a reviewer, a date, a next-review date, or the
    // explicit statement that the evidence was inspected — so an approval
    // cannot be implied, inherited or filled in on someone's behalf.
    const review = entry.review ?? {};
    if (review.status !== 'pending' && review.status !== 'approved') {
      fail(
        `${id}: review.status must be "pending" or "approved", got ` +
          `${JSON.stringify(review.status)}`,
      );
    }
    if (review.status === 'approved') {
      if (typeof review.reviewedBy !== 'string' || review.reviewedBy === '') {
        fail(`${id}: an approved review must name the reviewer`);
      }
      if (review.evidenceInspected !== true) {
        fail(
          `${id}: an approved review must assert evidenceInspected: true — ` +
            `approval means a human looked at the sources`,
        );
      }
      if (!ISO_DATE.test(review.reviewedOn ?? '')) {
        fail(`${id}: an approved review needs an ISO reviewedOn`);
      }
      if (!ISO_DATE.test(review.reviewDueOn ?? '')) {
        fail(`${id}: an approved review needs an ISO reviewDueOn`);
      }
      if (
        ISO_DATE.test(review.reviewedOn ?? '') &&
        ISO_DATE.test(review.reviewDueOn ?? '') &&
        review.reviewDueOn <= review.reviewedOn
      ) {
        fail(`${id}: reviewDueOn must be after reviewedOn`);
      }
    } else if (!ISO_DATE.test(review.preparedOn ?? '')) {
      fail(`${id}: a pending review needs an ISO preparedOn`);
    }

    for (const token of entry.distinctiveTokens ?? []) {
      if (typeof token !== 'string' || token === '') {
        fail(`${id}: a distinctiveToken is empty`);
        continue;
      }
      if (token !== token.toLowerCase()) {
        fail(`${id}: distinctiveToken "${token}" must be lowercase`);
      }
      if (GENERIC_TOKENS.has(token)) {
        fail(
          `${id}: distinctiveToken "${token}" is a generic word; matching on ` +
            `it would flag unrelated sites`,
        );
      }
    }

    const domains = [];
    for (const record of entry.domains ?? []) {
      const domain = record.domain;
      if (typeof domain !== 'string' || domain === '') {
        fail(`${id}: a domain entry has no domain`);
        continue;
      }
      if (domain !== domain.toLowerCase()) {
        fail(`${id}: domain "${domain}" must be lowercase`);
      }
      if (/[:/?#@]/.test(domain)) {
        fail(
          `${id}: "${domain}" looks like a URL or host, not a registrable ` +
            `domain — strip the scheme, userinfo, port and path`,
        );
        continue;
      }

      // The check that catches the real-world defect. Both halves are
      // needed:
      //
      //  - the suffix must be one the Public Suffix List actually LISTS.
      //    Without this, the list's implicit `*` rule treats any final label
      //    as a TLD, so the truncated `www.mizrahi-tefahot` that the Bank of
      //    Israel's dataset really stores would sail through as a
      //    "registrable domain" whose suffix is `mizrahi-tefahot`;
      //  - and the domain must be a suffix plus exactly one label, so a host
      //    like `www.fibi.co.il` is corrected to `fibi.co.il` rather than
      //    silently anchoring on the label `www`.
      if (!hasListedSuffix(domain)) {
        fail(
          `${id}: "${domain}" does not end in a suffix the Public Suffix List ` +
            `lists, so it is probably truncated, misspelled, or not a real ` +
            `domain`,
        );
        continue;
      }
      const registrable = registrableDomainOf(domain);
      if (registrable === null) {
        fail(
          `${id}: "${domain}" has no registrable domain per the Public Suffix ` +
            `List — it is probably truncated or not a domain at all`,
        );
        continue;
      }
      if (registrable !== domain) {
        fail(
          `${id}: "${domain}" is not a registrable domain; its registrable ` +
            `domain is "${registrable}". Use that instead.`,
        );
        continue;
      }

      const previous = domainOwner.get(domain);
      if (previous !== undefined && previous !== id) {
        fail(`"${domain}" is claimed by both ${previous} and ${id}`);
      }
      domainOwner.set(domain, id);

      const evidence = record.evidence ?? [];
      if (evidence.length === 0) {
        fail(`${id}: "${domain}" has no evidence; every domain needs a source`);
      }
      const distinct = new Set();
      const dates = [];
      for (const item of evidence) {
        if (!sourceIds.has(item.source)) {
          fail(
            `${id}: "${domain}" cites unknown source "${item.source}"`,
          );
          continue;
        }
        if (typeof item.publishedValue !== 'string' || item.publishedValue === '') {
          fail(
            `${id}: "${domain}" evidence from ${item.source} has no ` +
              `publishedValue — record what the source actually said`,
          );
        }
        // Optional, because the Bank of Israel publications carry no
        // per-record date. Validated when present so a typo cannot silently
        // make old evidence look recent.
        const on = item.publishedOn ?? declaredSources[item.source]?.publishedOn;
        if (on !== undefined) {
          if (!ISO_DATE.test(on)) {
            fail(
              `${id}: "${domain}" evidence from ${item.source} has a ` +
                `publishedOn that is not an ISO date: ${JSON.stringify(on)}`,
            );
          } else {
            dates.push(on);
          }
        }
        distinct.add(item.source);
      }

      // A source that explicitly cannot attest a domain must not be counted
      // towards the requirement, however many times it is cited.
      const countable = [...distinct].filter(
        (sourceId) =>
          declaredSources[sourceId]?.countsAs !==
          'entity existence only — NEVER a domain',
      );

      // Independence is counted over institutions, not documents. This is
      // the whole point: both Bank of Israel publications collapse to one
      // publisher here, so a domain named by both is still single-publisher.
      const publishers = [
        ...new Set(
          countable.map((sourceId) => declaredSources[sourceId]?.publisherId),
        ),
      ]
        .filter((publisher) => typeof publisher === 'string')
        .sort();

      // Gate 1b. Counted over PUBLISHERS, not sources, so three filings by
      // one bank still contribute zero third-party institutions.
      const thirdPartyPublishers = [
        ...new Set(
          countable
            .filter(
              (sourceId) =>
                declaredSources[sourceId]?.attestation === 'third_party',
            )
            .map((sourceId) => declaredSources[sourceId]?.publisherId),
        ),
      ]
        .filter((publisher) => typeof publisher === 'string')
        .sort();

      const independent = publishers.length >= REQUIRED_PUBLISHERS;
      const corroborated =
        thirdPartyPublishers.length >= REQUIRED_THIRD_PARTY_PUBLISHERS;
      const approved = review.status === 'approved';

      // Every unmet gate, in the order a reader should hear them. An array
      // rather than a string: there are three independent conditions now, and
      // enumerating their combinations as names does not scale.
      const blockedBy = [
        ...(independent ? [] : ['independence']),
        ...(corroborated ? [] : ['third_party_corroboration']),
        ...(approved ? [] : ['review']),
      ];

      dates.sort();
      const oldest = dates[0] ?? null;
      if (oldest !== null && today !== undefined) {
        const age = yearsBetween(oldest, today);
        if (age >= EVIDENCE_WARN_AFTER_YEARS) {
          warn(
            `${id}: "${domain}" rests partly on evidence published ${oldest}, ` +
              `about ${age} years old. It records what was true then, not ` +
              `what is true now — weigh this before approving.`,
          );
        }
      }

      domains.push({
        domain,
        sourceIds: countable.sort(),
        sourceCount: countable.length,
        publishers,
        publisherCount: publishers.length,
        thirdPartyPublishers,
        thirdPartyPublisherCount: thirdPartyPublishers.length,
        independence: independent ? 'independent' : 'single_publisher',
        oldestEvidenceOn: oldest,
        newestEvidenceOn: dates[dates.length - 1] ?? null,
        // All gates, and the unmet ones are recorded so the engine can say
        // which are missing rather than just staying silent.
        usable: blockedBy.length === 0,
        blockedBy,
      });
    }

    if (domains.length === 0) {
      fail(`${id}: no valid domains`);
      continue;
    }

    brands.push({
      id,
      sector: entry.sector,
      displayName: entry.displayName,
      distinctiveTokens: entry.distinctiveTokens ?? [],
      domains,
      reviewStatus: review.status,
      reviewedBy: review.status === 'approved' ? review.reviewedBy : null,
      reviewedOn: review.status === 'approved' ? review.reviewedOn : null,
      reviewDueOn: review.status === 'approved' ? review.reviewDueOn : null,
    });
  }

  if (problems.length > 0) {
    throw new Error(
      `brands.source.json failed validation (${problems.length} problem(s)):\n` +
        problems.map((p) => `  - ${p}`).join('\n'),
    );
  }

  return {
    registryVersion: raw.registryVersion,
    brands,
    sources: declaredSources,
    warnings,
  };
}

/** Renders the generated TypeScript module. */
export function render({ registryVersion, brands, sources, digest }) {
  const json = JSON.stringify(brands, null, 2);
  const sourceJson = JSON.stringify(
    Object.fromEntries(
      Object.entries(sources).map(([id, value]) => [
        id,
        {
          publisherId: value.publisherId,
          publisher: value.publisher,
          attestation: value.attestation,
          title: value.title,
          urls: value.urls,
          publishedOn: value.publishedOn ?? null,
          retrievedOn: value.retrievedOn,
          countsAs: value.countsAs,
        },
      ]),
    ),
    null,
    2,
  );

  const domainCount = brands.reduce((sum, b) => sum + b.domains.length, 0);
  const usableCount = brands.reduce(
    (sum, b) => sum + b.domains.filter((d) => d.usable).length,
    0,
  );

  return `// GENERATED FILE — DO NOT EDIT.
// Produced by scripts/build_brands.mjs from
// src/url/data/brands/brands.source.json.
// Regenerate with \`npm run build:brands\`;
// test/url/brand_registry.test.ts fails if this file and the source disagree.
//
// NOTHING HERE IS A SAFETY CLAIM. A domain listed below is a domain an
// authoritative publisher associated with an organisation. A real bank's real
// domain can still serve a compromised or malicious page. See
// src/url/data/brands/README.md.

/// Bumped on every registry change, and reported as \`sourceVersion\` on every
/// finding the registry produces, so an old finding stays traceable.
export const BRAND_REGISTRY_VERSION = '${registryVersion}';

/// SHA-256 of brands.source.json, so staleness is detectable without it.
export const BRAND_REGISTRY_DIGEST = '${digest}';

export const BRAND_ENTRY_COUNT = ${brands.length};
export const BRAND_DOMAIN_COUNT = ${domainCount};

/// Domains that cleared BOTH gates — independent publishers and human
/// review — and may therefore attribute and anchor findings.
export const USABLE_DOMAIN_COUNT = ${usableCount};

/// Distinct PUBLISHERS a domain needs. Publications of one institution
/// collapse to one publisher.
export const REQUIRED_PUBLISHERS = ${REQUIRED_PUBLISHERS};

/// Of those publishers, how many must NOT be the subject of the claim.
/// An organisation's own filings can corroborate a third party but can never
/// be the only voices.
export const REQUIRED_THIRD_PARTY_PUBLISHERS = ${REQUIRED_THIRD_PARTY_PUBLISHERS};

/// A gate a domain has not cleared.
export type BlockedBy =
  /// Fewer than \`REQUIRED_PUBLISHERS\` distinct publishing institutions.
  | 'independence'
  /// Enough publishers, but all of them are the subject of the claim.
  | 'third_party_corroboration'
  /// No named human has inspected the evidence.
  | 'review';

/// One domain an authoritative publisher associated with a brand.
export interface BrandDomainRecord {
  readonly domain: string;
  /// Ids of the distinct sources that named THIS domain.
  readonly sourceIds: readonly string[];
  readonly sourceCount: number;
  /// Distinct publishing INSTITUTIONS behind those sources. Two
  /// publications of one institution appear here once.
  readonly publishers: readonly string[];
  readonly publisherCount: number;
  /// The subset of \`publishers\` that are not the subject of the claim.
  readonly thirdPartyPublishers: readonly string[];
  readonly thirdPartyPublisherCount: number;
  readonly independence: 'independent' | 'single_publisher';
  /// Dates of the dated evidence items, if any. Null where no source
  /// publishes a date — the Bank of Israel publications do not.
  readonly oldestEvidenceOn: string | null;
  readonly newestEvidenceOn: string | null;
  /// Whether this domain may produce attribution and anchor findings.
  /// False means "listed, but not evidence" — it still protects the domain
  /// from being reported as an imitation of its own brand.
  readonly usable: boolean;
  /// Every gate not cleared. Empty exactly when \`usable\`.
  readonly blockedBy: readonly BlockedBy[];
}

export interface BrandRecord {
  readonly id: string;
  readonly sector: string;
  readonly displayName: { readonly he?: string; readonly en: string; readonly ar?: string };
  readonly distinctiveTokens: readonly string[];
  readonly domains: readonly BrandDomainRecord[];
  readonly reviewStatus: 'pending' | 'approved';
  /// Null until a named human has inspected the evidence and approved it.
  readonly reviewedBy: string | null;
  readonly reviewedOn: string | null;
  readonly reviewDueOn: string | null;
}

export interface SourceRecord {
  /// The publishing INSTITUTION. Sources sharing this are not independent.
  readonly publisherId: string;
  readonly publisher: string;
  /// Whether the publisher is the subject of its own claim. A
  /// \`first_party\` source is self-attestation: stronger than a web-page
  /// claim when filed under a statutory duty, but never corroboration on its
  /// own.
  readonly attestation: 'first_party' | 'third_party';
  readonly title: string;
  readonly urls: readonly string[];
  /// When the source itself was published, where it states one.
  readonly publishedOn: string | null;
  readonly retrievedOn: string;
  readonly countsAs?: string;
}

/// Where each claim came from, for provenance in the finding text.
export const BRAND_SOURCES: Readonly<Record<string, SourceRecord>> = ${sourceJson};

export const BRANDS: readonly BrandRecord[] = ${json};
`;
}

const raw = JSON.parse(readFileSync(source, 'utf8'));
// A clock is read HERE, in the build, and never in the engine, which stays a
// pure function. The date only decides whether to print an age warning.
const built = buildRegistry(raw, {
  today: new Date().toISOString().slice(0, 10),
});
const digest = createHash('sha256')
  .update(readFileSync(source, 'utf8'), 'utf8')
  .digest('hex');
writeFileSync(target, render({ ...built, digest }), 'utf8');

const domains = built.brands.reduce((sum, b) => sum + b.domains.length, 0);
const usable = built.brands.reduce(
  (sum, b) => sum + b.domains.filter((d) => d.usable).length,
  0,
);
const independent = built.brands.reduce(
  (sum, b) => sum + b.domains.filter((d) => d.independence === 'independent').length,
  0,
);
console.log(
  `brand_registry.ts: ${built.brands.length} brands, ${domains} domains ` +
    `(${usable} usable, ${domains - usable} listed-only; ${independent} have ` +
    `cleared independence), version ${built.registryVersion}, ` +
    `digest ${digest.slice(0, 12)}…`,
);
for (const warning of built.warnings) {
  console.warn(`  warning: ${warning}`);
}
