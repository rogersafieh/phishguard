// The real sources Feature 005 knows about.
//
// CERT Polska is registered so the licence gate has something real to refuse.
// Its download URL, category wording, thresholds and limits are deliberately
// UNSET: they are learned only by reading the live service once G6 is
// effective (plan A8, A10; T552, T553). Until then the sync job refuses it,
// and no code path can fetch it.

import type { SourceDescriptor } from './types.ts';

export const CERT_PL_WARNING_LIST: SourceDescriptor = Object.freeze({
  id: 'cert-pl-warning-list',
  displayName: 'CERT Polska — Warning List',
  // CERT Polska asks integrators to block subdomains of listed domains too
  // (licence-register entry 1, `semantics`).
  matchType: 'domain_and_subdomains',
  format: 'domain_list',
  // The source publishes NO category field (verified 2026-11-25), so none is stored.
  defaultCategory: null,
  listingDescription: 'This domain appears on the CERT Polska Warning List.',
  fetchUrl: null,
  // The source asks for updates every 5 minutes; the staleness threshold is a
  // proposal to be confirmed from measurement.
  staleAfterMs: 30 * 60 * 1000,
  lookupTimeoutMs: 1500,
  rollbackHorizonGenerations: 0,
  limits: Object.freeze({ maxBytes: 0, maxEntries: 0, maxLineLength: 0, chunkRows: 0, gcRowsPerRun: 0 }),
  gates: null,
});

export const SOURCE_CATALOGUE: readonly SourceDescriptor[] = Object.freeze([CERT_PL_WARNING_LIST]);
