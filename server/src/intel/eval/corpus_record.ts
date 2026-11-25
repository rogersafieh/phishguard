// T522: the corpus RECORD schema, its validation and its statistics
// (corpus-protocol.md §1–§3; owner authorisation of 2026-11-25).
//
// EVALUATION TOOLING ONLY. Not imported by the Worker, the sync job or the
// lookup path (test/intel/boundaries.test.ts). No network access: it works on
// records a human or the assistant already transcribed from PUBLIC pages. It
// visits, resolves and submits nothing.
//
// WHAT IT ENFORCES
//   - every link is stored DEFANGED (never clickable);
//   - a phishing label comes only from an eligible channel (§3.1), never from a
//     feed under evaluation (CERT Polska or anything that includes it, §3.2);
//   - every item carries provenance (publisher, URL, retrieval date), the
//     licence/terms note, a campaign id, its ORIGINAL observation time with an
//     explicit precision (or null: unknown, never guessed), and a label
//     CONFIDENCE and STATUS;
//   - an item whose observation time is unknown cannot enter the holdout.
//
// Records are kept OUTSIDE the repository (storage.ts). Only counts and the
// holdout seal are ever committed.

export type CorpusLabel = 'phishing' | 'legitimate';

/// How firmly the label is established.
///   adjudicated   two annotators and an adjudicator agree (corpus-protocol §6)
///   single_source one eligible channel names it; not yet double-annotated
///   candidate     proposed (e.g. a popular origin); NOT a label until annotated
export type LabelStatus = 'adjudicated' | 'single_source' | 'candidate';
export type LabelConfidence = 'high' | 'medium' | 'low' | 'unannotated';

export const ELIGIBLE_CHANNELS = [
  'incd_public_advisory',
  'brand_owner_published_warning',
  'official_body_published_warning',
  'vendor_or_press_citing_official_warning',
  'security_vendor_research_report',
  'owner_published_official_domain',
  'crux_origin_candidate',
] as const;
export type LabelChannel = (typeof ELIGIBLE_CHANNELS)[number];

/// Channels that may NEVER establish a label (corpus-protocol §3.2).
export const FORBIDDEN_CHANNELS: readonly string[] = [
  'cert_pl_warning_list',
  'any_feed_under_evaluation',
  'aggregator_including_evaluated_feed',
  'rdap',
  'certificate_transparency',
  'domain_age',
  'fr24_finding',
  'ai_analysis',
  'majestic_million',
  'tranco',
];

export type ObservationPrecision = 'day' | 'month' | 'year' | 'unknown';
export type Sector = 'bank' | 'delivery' | 'government' | 'utility' | 'telecom' | 'retail' | 'toll_or_traffic' | 'other';
export type Language = 'he' | 'ar' | 'en' | 'other';

export interface Citation {
  readonly publisher: string;
  readonly url: string;
  /// The page's own publication date (ISO day), or null when it prints none.
  readonly publishedAt: string | null;
  /// When we read it (ISO day).
  readonly retrievedAt: string;
}

export interface CorpusRecord {
  readonly id: string;
  readonly label: CorpusLabel;
  readonly labelStatus: LabelStatus;
  readonly labelConfidence: LabelConfidence;
  readonly labelChannel: LabelChannel;
  /// DEFANGED link, exactly as published or as transcribed.
  readonly defangedUrl: string;
  /// t₀ as an ISO string at its stated precision, or null when the source gives none.
  readonly observedAt: string | null;
  readonly observedAtPrecision: ObservationPrecision;
  readonly campaignId: string;
  readonly brand: string;
  readonly sector: Sector;
  readonly language: Language;
  readonly channel: 'sms' | 'email' | 'whatsapp' | 'web' | 'unknown';
  /// Threat sits at a path on a SHARED host (D10): its own stratum.
  readonly pathSpecific: boolean;
  readonly citation: Citation;
  /// The source's stated reuse terms, short, and how we use the item.
  readonly licenceNote: string;
  readonly notes: string;
}

export type Problem = { readonly id: string; readonly problem: string };

const CLICKABLE = /^[a-z][a-z0-9+.-]*:\/\//i;
const DEFANGED_SCHEME = /^hxxps?:\/\//i;

/// A link is defanged when it has no live scheme and every dot of its host is bracketed.
export function isDefanged(url: string): boolean {
  if (CLICKABLE.test(url) && !DEFANGED_SCHEME.test(url)) return false;
  const host = url.replace(DEFANGED_SCHEME, '').split(/[/?#]/)[0] ?? '';
  return host.includes('[.]') && !host.replace(/\[\.\]/g, '').includes('.');
}

/// The hostname of a defanged link, for matching IN MEMORY only.
export function hostnameOf(defangedUrl: string): string {
  const host = defangedUrl.replace(DEFANGED_SCHEME, '').split(/[/?#]/)[0] ?? '';
  return host.replace(/\[\.\]/g, '.').toLowerCase();
}

export function validateRecord(r: CorpusRecord): Problem[] {
  const problems: Problem[] = [];
  const bad = (problem: string) => problems.push({ id: r.id, problem });
  if (!isDefanged(r.defangedUrl)) bad('link is not defanged');
  if (FORBIDDEN_CHANNELS.includes(r.labelChannel as string)) bad('label channel is forbidden (§3.2)');
  if (!(ELIGIBLE_CHANNELS as readonly string[]).includes(r.labelChannel)) bad('label channel is not an eligible channel (§3.1)');
  if (r.label === 'legitimate' && r.labelChannel !== 'crux_origin_candidate' && r.labelChannel !== 'owner_published_official_domain') {
    bad('a legitimate label needs the owner\'s published domain or a CrUX candidate');
  }
  if (r.label === 'phishing' && (r.labelChannel === 'crux_origin_candidate' || r.labelChannel === 'owner_published_official_domain')) {
    bad('a phishing label cannot come from a popularity list or an owner\'s own domain');
  }
  if (r.labelChannel === 'crux_origin_candidate' && r.labelStatus !== 'candidate') bad('a CrUX origin is only ever a candidate until annotated');
  if (r.labelStatus === 'candidate' && r.labelConfidence !== 'unannotated') bad('a candidate has no confidence yet');
  if (r.labelStatus === 'adjudicated' && r.labelConfidence === 'unannotated') bad('an adjudicated label has a confidence');
  if (r.citation.publisher.trim() === '' || !/^https:\/\//.test(r.citation.url)) bad('citation needs a publisher and an https URL');
  if (!/^\d{4}-\d{2}-\d{2}$/.test(r.citation.retrievedAt)) bad('citation needs a retrieval date');
  if (r.citation.publishedAt !== null && !/^\d{4}-\d{2}-\d{2}$/.test(r.citation.publishedAt)) bad('publishedAt is an ISO day or null');
  if (r.licenceNote.trim() === '') bad('licence note is required');
  if (r.campaignId.trim() === '') bad('campaign id is required');
  if ((r.observedAt === null) !== (r.observedAtPrecision === 'unknown')) bad('observedAt is null exactly when its precision is unknown');
  if (r.observedAt !== null && !Number.isFinite(Date.parse(r.observedAt))) bad('observedAt is not a date');
  // The snapshot/retrieval date is NOT the observation time: never allowed to stand in for it.
  if (r.observedAt !== null && r.observedAt.slice(0, 10) === r.citation.retrievedAt && r.citation.publishedAt !== r.citation.retrievedAt && r.label === 'phishing') {
    bad('observedAt equals our retrieval date but the page does not date the observation: the retrieval date is not the observation time');
  }
  return problems;
}

export interface CorpusStats {
  readonly total: number;
  readonly byLabel: Record<string, number>;
  readonly byLabelStatus: Record<string, number>;
  readonly byConfidence: Record<string, number>;
  readonly byChannel: Record<string, number>;
  readonly bySector: Record<string, number>;
  readonly byLanguage: Record<string, number>;
  readonly byObservationPrecision: Record<string, number>;
  readonly campaigns: number;
  readonly pathSpecific: number;
  readonly undated: number;
  /// Phishing items usable as hostname-level ground truth: not path-specific,
  /// not a candidate.
  readonly hostnameLevelPhishing: number;
  /// Legitimate items that are labels (not candidates).
  readonly confirmedLegitimate: number;
  readonly legitimateCandidates: number;
}

const tally = <T>(items: readonly T[], key: (t: T) => string): Record<string, number> => {
  const out: Record<string, number> = {};
  for (const item of items) out[key(item)] = (out[key(item)] ?? 0) + 1;
  return Object.fromEntries(Object.entries(out).sort(([a], [b]) => a.localeCompare(b)));
};

export function corpusStats(records: readonly CorpusRecord[]): CorpusStats {
  return {
    total: records.length,
    byLabel: tally(records, (r) => r.label),
    byLabelStatus: tally(records, (r) => r.labelStatus),
    byConfidence: tally(records, (r) => r.labelConfidence),
    byChannel: tally(records, (r) => r.labelChannel),
    bySector: tally(records, (r) => r.sector),
    byLanguage: tally(records, (r) => r.language),
    byObservationPrecision: tally(records, (r) => r.observedAtPrecision),
    campaigns: new Set(records.map((r) => r.campaignId)).size,
    pathSpecific: records.filter((r) => r.pathSpecific).length,
    undated: records.filter((r) => r.observedAt === null).length,
    hostnameLevelPhishing: records.filter((r) => r.label === 'phishing' && !r.pathSpecific && r.labelStatus !== 'candidate').length,
    confirmedLegitimate: records.filter((r) => r.label === 'legitimate' && r.labelStatus !== 'candidate').length,
    legitimateCandidates: records.filter((r) => r.label === 'legitimate' && r.labelStatus === 'candidate').length,
  };
}

/// Why a corpus cannot yet support a holdout, against the sealed requirements.
export function feasibility(stats: CorpusStats, required: { minLegitimate: number; minPhishing: number }, splits = 2) {
  const phishingNeeded = required.minPhishing * splits;
  const legitimateNeeded = required.minLegitimate * splits;
  return {
    phishingHave: stats.hostnameLevelPhishing,
    phishingNeededForBothSplits: phishingNeeded,
    phishingShortfall: Math.max(0, phishingNeeded - stats.hostnameLevelPhishing),
    legitimateConfirmedHave: stats.confirmedLegitimate,
    legitimateCandidatesHave: stats.legitimateCandidates,
    legitimateNeededForBothSplits: legitimateNeeded,
    legitimateShortfallConfirmed: Math.max(0, legitimateNeeded - stats.confirmedLegitimate),
    feasible: stats.hostnameLevelPhishing >= phishingNeeded && stats.confirmedLegitimate >= legitimateNeeded,
  };
}
