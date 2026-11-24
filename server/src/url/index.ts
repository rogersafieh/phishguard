// Public surface of the URL evidence engine (Feature 3, Milestones 1 and 2a).
//
// The engine is deliberately NOT wired into the router or `/v1/analyze` yet
// (owner decision Q5): it is a pure, reusable backend module with its own
// tests. A later milestone adds an independent URL-check endpoint that works
// without Anthropic credentials, at which point this is what it calls.
//
// Guarantees this module makes, each with a test behind it:
//  - zero network requests, zero DNS, zero file I/O at request time;
//  - no risk score, and no claim that any URL is safe;
//  - the strongest positive statement is `attribution` — who a domain belongs
//    to, per named sources — which is never a safety claim;
//  - every piece of evidence names its source and that source's version;
//  - no path, query, fragment or userinfo appears in any output field.

export { analyseUrlsInText, URL_ENGINE_VERSION } from './analyse.ts';
export type {
  MessageUrlAnalysis,
  UrlAnalysis,
  UrlEngineOptions,
} from './analyse.ts';
export { STRUCTURAL_RULES_VERSION } from './evidence.ts';
export type {
  EvidenceCode,
  EvidenceKind,
  EvidenceSource,
  UrlEvidence,
} from './evidence.ts';
export { normaliseUrl } from './normalise.ts';
export type { NormalisedUrl, NormaliseResult } from './normalise.ts';
export {
  PUBLIC_SUFFIX_LIST_VERSION,
  publicSuffixOf,
  registrableDomainOf,
} from './psl.ts';
export { MAX_URLS_PER_MESSAGE, extractCandidates } from './extract.ts';
export type { UrlCandidate } from './extract.ts';

// --- M2a: brand attribution and impersonation ----------------------------
export {
  BRAND_REGISTRY_VERSION,
  MIN_LABEL_LENGTH,
  brandEvidence,
  usableAnchorCount,
} from './brand.ts';
export type { BrandMatchOptions } from './brand.ts';
export {
  BRANDS,
  BRAND_ENTRY_COUNT,
  BRAND_DOMAIN_COUNT,
  REQUIRED_PUBLISHERS,
  USABLE_DOMAIN_COUNT,
} from './data/brands/brand_registry.ts';
export type {
  BlockedBy,
  BrandDomainRecord,
  BrandRecord,
} from './data/brands/brand_registry.ts';
export { CONFUSABLES_VERSION, areConfusable, skeleton } from './skeleton.ts';
export {
  IL_ZONE_POLICY_VERSION,
  ilZoneEvidence,
  isRestrictedZone,
  restrictedZones,
} from './il_zones.ts';
