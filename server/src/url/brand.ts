// Brand attribution and impersonation detection, from the versioned registry.
//
// THE TWO CLAIMS THIS MODULE MAKES, AND HOW THEY DIFFER
// -----------------------------------------------------
//  1. ATTRIBUTION — "this registrable domain is one an authoritative
//     publisher associated with Bank X". A statement about ownership. It is
//     emphatically NOT a statement that the URL is safe, and the text says so
//     every time.
//  2. IMPERSONATION — "this host's name is visually indistinguishable from
//     Bank X's, but the domain is not Bank X's". A `suspicious_indicator`:
//     worth looking at, never a verdict. Two unrelated organisations can
//     legitimately look alike.
//
// WHY THE EVIDENCE BAR GATES BOTH
// -------------------------------
// A registry record is a claim about who owns what. Get it wrong and you do
// not get a failing test — you get a confident, sourced, false accusation
// against a real company, or you tell a real bank's customers that the real
// site is a fake. So a domain must be named by at least two distinct
// authoritative sources before it may attribute anything or anchor any
// finding. Records below that bar are still LISTED, because listing is
// fail-safe: it protects the domain from being reported as an imitation of its
// own brand (guard G1) while claiming nothing about it.
//
// WHY THERE IS NO CDN / PROXY ALLOWLIST HERE
// ------------------------------------------
// The obvious false-positive class for brand matching is legitimate
// infrastructure that carries a customer's brand name —
// `www.bankleumi.co.il.edge.acme-cdn.net`. This module cannot produce that
// false positive, because it compares ONLY the registrable label. For that
// host the registrable domain is `acme-cdn.net` and the label is `acme-cdn`,
// which resembles no brand. The brand name sits in the subdomain, where this
// module never looks. (M1's `embedded_domain_in_subdomain` already reports
// that shape from the Public Suffix List alone, with its own documented
// benign causes.) An allowlist becomes necessary only when M2b adds token and
// subdomain matching; shipping an unsourced one now would add data we cannot
// cite.
//
// Zero network, and pure by default: no clock is read unless the caller passes
// `now`, so the same input gives the same output.

import {
  BRANDS,
  BRAND_REGISTRY_VERSION,
  BRAND_SOURCES,
  REQUIRED_PUBLISHERS,
} from './data/brands/brand_registry.ts';
import type {
  BrandDomainRecord,
  BrandRecord,
} from './data/brands/brand_registry.ts';
import { CONFUSABLES_VERSION, skeleton } from './skeleton.ts';
import { isRestrictedZone } from './il_zones.ts';
import type { NormalisedUrl } from './normalise.ts';
import type { UrlEvidence } from './evidence.ts';

/// Shortest registrable label that may anchor or be compared.
///
/// Guard G4. Skeleton matching is EXACT equality, not a distance threshold,
/// so short labels are far less dangerous here than they would be for edit
/// distance — but a one- to three-character label is still so easily collided
/// with that a match would carry no information. Four is the shortest label
/// in the current registry (`fibi`).
export const MIN_LABEL_LENGTH = 4;

export interface BrandMatchOptions {
  /// Overrides the vendored registry. For tests only: it lets a test prove
  /// the matching algorithm works independently of whether a given brand has
  /// cleared the evidence bar yet.
  readonly registry?: readonly BrandRecord[];
  /// When supplied, records past their review-due date also emit
  /// `brand_registry_stale`. Omitted by default so the engine reads no clock
  /// and stays a pure function.
  readonly now?: string;
}

interface Anchor {
  readonly brand: BrandRecord;
  readonly domain: string;
  readonly label: string;
  readonly skeleton: string;
}

interface Listing {
  readonly brand: BrandRecord;
  readonly record: BrandDomainRecord;
  readonly usable: boolean;
}

interface Index {
  /// Every listed domain → its brand, whether or not it cleared the gates.
  readonly byDomain: ReadonlyMap<string, Listing>;
  /// Only domains that cleared both gates, for comparison.
  readonly anchors: readonly Anchor[];
}

/// Plain-language reasons a provisional record is not usable — one clause per
/// unmet gate, joined so the text reads as a sentence however many apply.
function whyBlocked(record: BrandDomainRecord): string {
  const reasons = record.blockedBy.map((gate) => {
    switch (gate) {
      case 'independence':
        return (
          `its evidence comes from ${record.publisherCount} publishing ` +
          `institution rather than the ${REQUIRED_PUBLISHERS} required — two ` +
          `publications of one institution are not independent corroboration`
        );
      case 'third_party_corroboration':
        return (
          `every source for it is published by the organisation it is about, ` +
          `and self-attestation is not corroboration however formally it is ` +
          `filed`
        );
      case 'review':
        return 'no human reviewer has inspected its evidence yet';
      default:
        return 'a gate was not cleared for an unrecorded reason';
    }
  });

  if (reasons.length === 0) {
    return 'for an unrecorded reason';
  }
  if (reasons.length === 1) {
    return `because ${reasons[0]}`;
  }
  return (
    `because ${reasons.slice(0, -1).join(', because ')}, and because ` +
    `${reasons[reasons.length - 1]}`
  );
}

/// The vendored registry's index, built once at module load.
const DEFAULT_INDEX = buildIndex(BRANDS);

function buildIndex(registry: readonly BrandRecord[]): Index {
  const byDomain = new Map<string, Listing>();
  const anchors: Anchor[] = [];

  for (const brand of registry) {
    for (const record of brand.domains) {
      byDomain.set(record.domain, { brand, record, usable: record.usable });
      if (!record.usable) {
        continue;
      }
      const label = labelOf(record.domain);
      // `.length` rather than a code-point spread: a registry domain is
      // validated ASCII at build time, so the two agree, and this runs for
      // every URL analysed.
      if (label === null || label.length < MIN_LABEL_LENGTH) {
        continue;
      }
      anchors.push({
        brand,
        domain: record.domain,
        label,
        skeleton: skeleton(label),
      });
    }
  }

  return { byDomain, anchors };
}

/// The registered label of a registrable domain — everything left of the
/// public suffix. `bankleumi.co.il` → `bankleumi`.
function labelOf(registrableDomain: string): string | null {
  const dot = registrableDomain.indexOf('.');
  if (dot <= 0) {
    return null;
  }
  return registrableDomain.slice(0, dot);
}

/// The registered label as the MESSAGE spelled it, rather than as IDNA
/// rewrote it, or `null` when the two spellings cannot be lined up.
///
/// IDNA converts each label independently, so the raw host and the canonical
/// host have the same number of labels, and the registered label sits at the
/// same index in both. That index is the number of subdomain labels, which is
/// the difference between the host's label count and the registrable
/// domain's.
///
/// Returns `null` rather than guessing if the counts disagree — an
/// unalignable raw spelling must not silently shift the comparison onto the
/// wrong label.
function rawRegisteredLabel(
  url: NormalisedUrl,
  rawHostRegion: string,
): string | null {
  if (rawHostRegion === '' || url.registrableDomain === null) {
    return null;
  }
  const hostLabels = url.host.split('.');
  const rawLabels = rawHostRegion.split('.');
  if (rawLabels.length !== hostLabels.length) {
    return null;
  }
  const index = hostLabels.length - url.registrableDomain.split('.').length;
  const raw = rawLabels[index];
  if (raw === undefined || raw === '') {
    return null;
  }
  // The canonical host is already lowercase; the raw spelling may not be, and
  // `ＧＯＶ` must fold before it can match `gov`.
  return raw.toLowerCase();
}

/// Evidence about [url] derived from the brand registry.
///
/// [rawHostRegion] is the host exactly as the message spelled it, and it is
/// REQUIRED for cross-script homographs to be detectable at all. The
/// canonical host is punycode — `аррӏе.com` becomes `xn--80ak6aa92e.com` —
/// and the skeleton of `xn--80ak6aa92e` resembles nothing. The Unicode
/// spelling is the only form in which `аррӏе` and `apple` collapse onto the
/// same skeleton, so the comparison is made against the raw label and the
/// canonical label both.
export function brandEvidence(
  url: NormalisedUrl,
  rawHostRegion: string,
  options: BrandMatchOptions = {},
): readonly UrlEvidence[] {
  const index =
    options.registry === undefined ? DEFAULT_INDEX : buildIndex(options.registry);

  const registrable = url.registrableDomain;
  if (registrable === null) {
    // An IP literal, or a host whose registrable domain the Public Suffix
    // List cannot determine. There is nothing for a brand to match against,
    // and M1 already reports both conditions.
    return [coverage(index, 'this host has no registrable domain to compare')];
  }

  const evidence: UrlEvidence[] = [];

  // ---- G1: the domain is itself in the registry -------------------------
  // A brand's own domain can never be an impersonation of that brand, so
  // this returns before any matching runs. This is the guard that protects
  // every listed domain, including ones below the evidence bar.
  const listed = index.byDomain.get(registrable);
  if (listed !== undefined) {
    if (listed.usable) {
      evidence.push(attribution(listed.brand, registrable));
      const stale = stalenessOf(listed.brand, options.now);
      if (stale !== undefined) {
        evidence.push(stale);
      }
    } else {
      // The owner's rule: a provisional record must never produce
      // public-facing attribution. It still suppressed every impersonation
      // finding above, which is the protection it exists to give.
      evidence.push({
        kind: 'limitation',
        code: 'brand_registry_coverage',
        source: 'brand_registry',
        sourceVersion: BRAND_REGISTRY_VERSION,
        basis:
          `${registrable} is recorded against ${listed.brand.displayName.en} ` +
          `as a PROVISIONAL entry, ${whyBlocked(listed.record)}. This engine ` +
          `will therefore not state whose domain it is. The record exists ` +
          `only to prevent the domain being reported as an imitation of its ` +
          `own brand`,
      });
    }
    return evidence;
  }

  // ---- G4: label long enough to carry information -----------------------
  const label = labelOf(registrable);
  // The canonical host is always ASCII (IDNA punycodes anything else), so
  // UTF-16 length and code-point count agree here.
  if (label === null || label.length < MIN_LABEL_LENGTH) {
    return [
      coverage(
        index,
        `the registered name "${label ?? registrable}" is shorter than ` +
          `${MIN_LABEL_LENGTH} characters, where a look-alike match would ` +
          `carry no information`,
      ),
    ];
  }

  // ---- Stage 1: confusable skeleton -------------------------------------
  // Compare on both spellings: the canonical label catches same-script
  // tricks (`rn` for `m`, which survives IDNA because it is already ASCII),
  // and the raw label catches cross-script homographs, which do not.
  const rawLabel = rawRegisteredLabel(url, rawHostRegion);
  const targets = new Set([skeleton(label)]);
  // Only skeletonise the raw spelling when it actually differs. For a
  // pure-ASCII host the two labels are identical, which is the common case,
  // and skeletonising twice doubled the cost of the hot path for nothing.
  if (rawLabel !== null && rawLabel !== label) {
    targets.add(skeleton(rawLabel));
  }
  /// What to show the reader: the spelling they actually saw.
  const displayedLabel = rawLabel ?? label;

  for (const anchor of index.anchors) {
    if (anchor.label === label) {
      // G9: byte-identical name under a different public suffix. Brands
      // routinely hold the same name in several zones and the registry
      // cannot be assumed complete, so this is a fact, not a finding.
      evidence.push({
        kind: 'observation',
        code: 'brand_label_other_suffix',
        source: 'brand_registry',
        sourceVersion: BRAND_REGISTRY_VERSION,
        basis:
          `the registered name "${label}" is the same as in ${anchor.domain}, ` +
          `recorded against ${anchor.brand.displayName.en}, but under a ` +
          `different suffix. Organisations commonly register their name in ` +
          `several zones, so this is not by itself a sign of imitation`,
      });
      continue;
    }

    if (!targets.has(anchor.skeleton)) {
      continue;
    }

    // G5: a host inside a restricted Israeli zone cannot be an outsider
    // imitating a brand, because only an authorised body can hold the name.
    // The resemblance is still recorded, as an observation.
    if (isRestrictedZone(url.publicSuffix)) {
      evidence.push({
        kind: 'observation',
        code: 'brand_resemblance_known_infrastructure',
        source: 'brand_registry',
        sourceVersion: BRAND_REGISTRY_VERSION,
        basis:
          `"${displayedLabel}" looks like ${anchor.brand.displayName.en}'s ` +
          `name, but this host is in the restricted zone "${url.publicSuffix ?? ''}", ` +
          `which only an authorised body can register — so it is not an ` +
          `outside party imitating the brand`,
      });
      continue;
    }

    evidence.push({
      kind: 'suspicious_indicator',
      code: 'brand_confusable_host',
      source: 'unicode_confusables',
      sourceVersion: `${CONFUSABLES_VERSION}+${BRAND_REGISTRY_VERSION}`,
      basis:
        `the registered name "${displayedLabel}" is not the same text as ` +
        `"${anchor.label}" but is visually indistinguishable from it after ` +
        `Unicode confusable mapping, and "${anchor.label}" is the registered name of ` +
        `${anchor.domain}, recorded against ${anchor.brand.displayName.en}. ` +
        `This domain is ${registrable}, which is not one of that ` +
        `organisation's recorded domains. Look-alike names can also occur ` +
        `between unrelated organisations, so this is a reason to look, not a ` +
        `conclusion`,
    });
  }

  if (!evidence.some((item) => item.kind === 'suspicious_indicator')) {
    evidence.push(
      coverage(index, `no registry entry matches the name "${label}"`),
    );
  }

  return evidence;
}

function attribution(brand: BrandRecord, domain: string): UrlEvidence {
  const record = brand.domains.find((entry) => entry.domain === domain);
  const sources = (record?.sourceIds ?? [])
    .map((id) => {
      const source = BRAND_SOURCES[id];
      if (source === undefined) {
        return id;
      }
      // Say which claims are the organisation's own. A reader weighing an
      // attribution should not have to look up whether the corroboration
      // came from somewhere other than the subject.
      const voice =
        source.attestation === 'first_party'
          ? "the organisation's own filing"
          : 'third party';
      return (
        `${source.publisher} — ${source.title} (${voice}` +
        (source.publishedOn === null ? '' : `, published ${source.publishedOn}`) +
        `, retrieved ${source.retrievedOn})`
      );
    })
    .join('; ');

  return {
    kind: 'attribution',
    code: 'brand_domain_attribution',
    source: 'brand_registry',
    sourceVersion: BRAND_REGISTRY_VERSION,
    basis:
      `${domain} was published as a domain of ${brand.displayName.en}` +
      (brand.displayName.he === undefined ? '' : ` (${brand.displayName.he})`) +
      ` by ${record?.publisherCount ?? 0} independent publishing ` +
      `institutions, of which ${record?.thirdPartyPublisherCount ?? 0} ` +
      `${(record?.thirdPartyPublisherCount ?? 0) === 1 ? 'is' : 'are'} not ` +
      `the organisation itself: ${sources}. Reviewed by ` +
      `${brand.reviewedBy ?? 'unknown'} on ${brand.reviewedOn ?? 'unknown'}. ` +
      `This is a record of what those sources published, not a live ` +
      `ownership check: it does not establish who controls the domain today, ` +
      `because a domain can change hands after a source is published. And it ` +
      `is not a statement that the link is safe — a genuine domain can still ` +
      `serve a compromised page or redirect elsewhere, and no reputation ` +
      `source was consulted`,
  };
}

function stalenessOf(
  brand: BrandRecord,
  now: string | undefined,
): UrlEvidence | undefined {
  if (
    now === undefined ||
    brand.reviewDueOn === null ||
    now <= brand.reviewDueOn
  ) {
    return undefined;
  }
  return {
    kind: 'limitation',
    code: 'brand_registry_stale',
    source: 'brand_registry',
    sourceVersion: BRAND_REGISTRY_VERSION,
    basis:
      `the record for ${brand.displayName.en} was due for review on ` +
      `${brand.reviewDueOn} and has not been re-verified, so its evidence ` +
      `may no longer reflect reality`,
  };
}

/// The explicit "the registry does not recognise this" item.
///
/// Emitted on every host that produced no brand finding, because an empty
/// result reads as "checked and fine" to whoever sees it next.
function coverage(index: Index, why: string): UrlEvidence {
  return {
    kind: 'limitation',
    code: 'brand_registry_coverage',
    source: 'brand_registry',
    sourceVersion: BRAND_REGISTRY_VERSION,
    basis:
      `${why}. The registry holds ${index.anchors.length} verified ` +
      `comparable names, a deliberately small hand-verified set, so a host ` +
      `it does not recognise is unknown to it rather than trustworthy`,
  };
}

/// Exposed for tests and for the coverage report.
export function usableAnchorCount(): number {
  return DEFAULT_INDEX.anchors.length;
}

export { BRAND_REGISTRY_VERSION };
