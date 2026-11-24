// Public surface of the URL evidence engine (Feature 3, Milestone 1).
//
// The engine is deliberately NOT wired into the router or `/v1/analyze` yet
// (owner decision Q5): M1 is a pure, reusable backend module with its own
// tests. A later milestone adds an independent URL-check endpoint that works
// without Anthropic credentials, at which point this is what it calls.
//
// Guarantees this module makes, each with a test behind it:
//  - zero network requests, zero DNS, zero file I/O at request time;
//  - no risk score and no safety claim;
//  - every piece of evidence names its source and that source's version;
//  - no path, query or fragment appears in any output field.

export { analyseUrlsInText, URL_ENGINE_VERSION } from './analyse.ts';
export type { MessageUrlAnalysis, UrlAnalysis } from './analyse.ts';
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
