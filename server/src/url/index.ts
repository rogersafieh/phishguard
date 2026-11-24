// Public surface of the URL evidence engine (Feature 3, Milestones 1 and 2a).
//
// WHERE THIS IS CALLED FROM
// -------------------------
// `routes/check_url.ts` — `POST /v1/check-url` (FR-24, Feature 004). That
// route calls `analyseUrlsInText` and projects the result onto the wire; it
// contains no parsing, no Public Suffix logic, no brand logic and no evidence
// construction, because this module owns all four.
//
// Still NOT wired into `/v1/analyze` (owner decision Q5). The AI path and the
// structural path remain separate endpoints, and only the structural one works
// without Anthropic credentials — which is the property FR-24 exists to give.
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
