// Source listing timestamps (owner instruction, 2026-11-25).
//
// CERT Polska's TXT list carries no per-entry time. Its JSON list does:
// `InsertDate` and, for removed entries, `DeleteDate` (verified 2026-11-25).
// So:
//   - routine active-list evaluation keeps using the lightweight TXT;
//   - the JSON is used ONLY to learn when the SOURCE says an entry was listed,
//     inside the existing combined download cadence (one download per 30 min,
//     any format) and the 64 MiB size cap.
//
// NEVER FABRICATED. An entry with no source timestamp has `listedAt: null`.
// The time at which WE downloaded a snapshot is never used as a listing time.
//
// WHAT THIS MEASURES, AND WHAT IT DOES NOT.
//   timeToListing()   independent corpus item observed at t0 → the source's own
//                     InsertDate. Only meaningful PROSPECTIVELY, or for items
//                     inside the source's retention window. A CURRENT snapshot
//                     cannot establish what was listed at a past date: an entry
//                     absent now may have been listed and expired, or never listed.
//   ingestionLag()    OUR first sight of an entry (the first TXT snapshot that
//                     contains it) minus the source's InsertDate. That is the
//                     latency of OUR observation, bounded below by our download
//                     spacing; it is not the source's detection latency.
//
// Evaluation tooling: no network access, not imported by the Worker or sync.

export interface ListingRecord {
  readonly domain: string;
  readonly insertedAt: number | null;
  readonly deletedAt: number | null;
}

export interface ListingTable {
  readonly records: readonly ListingRecord[];
  readonly byDomain: ReadonlyMap<string, ListingRecord>;
  readonly counts: {
    readonly records: number;
    readonly withInsertDate: number;
    readonly withDeleteDate: number;
    readonly unparseableDates: number;
    readonly duplicateDomains: number;
  };
}

const stamp = (value: unknown): { at: number | null; bad: boolean } => {
  if (value === null || value === undefined || value === '') return { at: null, bad: false };
  if (typeof value !== 'string') return { at: null, bad: true };
  // A timestamp WITHOUT an explicit offset is ambiguous: refuse to guess a zone.
  if (!/(Z|[+-]\d{2}:?\d{2})$/.test(value)) return { at: null, bad: true };
  const at = Date.parse(value);
  return Number.isFinite(at) ? { at, bad: false } : { at: null, bad: true };
};

/// Parses CERT Polska's v2 JSON list. Field names are the verified ones.
export function parseListingJson(bytes: Uint8Array): ListingTable {
  const parsed = JSON.parse(new TextDecoder().decode(bytes)) as unknown;
  const rows = (Array.isArray(parsed) ? parsed : []) as Record<string, unknown>[];
  const records: ListingRecord[] = [];
  const byDomain = new Map<string, ListingRecord>();
  let withInsert = 0;
  let withDelete = 0;
  let bad = 0;
  let dup = 0;
  for (const row of rows) {
    const raw = row.DomainAddress;
    if (typeof raw !== 'string') continue;
    const domain = raw.trim().toLowerCase();
    const inserted = stamp(row.InsertDate);
    const deleted = stamp(row.DeleteDate);
    if (inserted.bad || deleted.bad) bad += 1;
    if (inserted.at !== null) withInsert += 1;
    if (deleted.at !== null) withDelete += 1;
    const record: ListingRecord = { domain, insertedAt: inserted.at, deletedAt: deleted.at };
    records.push(record);
    const earlier = byDomain.get(domain);
    if (earlier !== undefined) dup += 1;
    // A domain listed, removed and listed again appears more than once: keep the LATEST listing.
    if (earlier === undefined || (record.insertedAt ?? 0) >= (earlier.insertedAt ?? 0)) byDomain.set(domain, record);
  }
  return {
    records,
    byDomain,
    counts: { records: records.length, withInsertDate: withInsert, withDeleteDate: withDelete, unparseableDates: bad, duplicateDomains: dup },
  };
}

/// The map a sync may hand to the parser: domain → the source's own InsertDate,
/// for ACTIVE records only. Absent entries stay null; nothing is filled in.
export function listedAtMap(table: ListingTable, nowMs: number): ReadonlyMap<string, number> {
  const out = new Map<string, number>();
  for (const r of table.byDomain.values()) {
    if (r.insertedAt === null) continue;
    if (r.deletedAt !== null && r.deletedAt <= nowMs) continue;
    out.set(r.domain, r.insertedAt);
  }
  return out;
}

export type TimeToListing =
  | { readonly status: 'listed_after_observation'; readonly latencyMs: number }
  | { readonly status: 'listed_before_observation'; readonly leadMs: number }
  | { readonly status: 'not_in_snapshot' }
  | { readonly status: 'listed_without_source_time' }
  | { readonly status: 'observation_time_unknown' };

/// Independent item (host, observed at t0) against the source's own listing time.
/// `not_in_snapshot` is NOT "never listed": the snapshot is current and retention is finite.
export function timeToListing(host: string, observedAt: number | null, table: ListingTable): TimeToListing {
  if (observedAt === null) return { status: 'observation_time_unknown' };
  const record = table.byDomain.get(host.toLowerCase());
  if (record === undefined) return { status: 'not_in_snapshot' };
  if (record.insertedAt === null) return { status: 'listed_without_source_time' };
  return record.insertedAt >= observedAt
    ? { status: 'listed_after_observation', latencyMs: record.insertedAt - observedAt }
    : { status: 'listed_before_observation', leadMs: observedAt - record.insertedAt };
}

export interface Snapshot {
  readonly at: number;
  readonly entries: ReadonlySet<string>;
}

const percentile = (sorted: readonly number[], p: number): number | null =>
  sorted.length === 0 ? null : (sorted[Math.min(sorted.length - 1, Math.floor(p * sorted.length))] as number);
const minutes = (ms: number | null) => (ms === null ? null : Math.round((ms / 60000) * 10) / 10);

/// For entries FIRST SEEN in a later snapshot (not in the previous one):
/// our first-sight time minus the source's InsertDate. Entries in the first
/// snapshot are excluded (we cannot know when we would have first seen them).
export function ingestionLag(snapshots: readonly Snapshot[], table: ListingTable) {
  const lags: number[] = [];
  let firstSeen = 0;
  let withSourceTime = 0;
  let negative = 0;
  const seen = new Set<string>(snapshots[0]?.entries ?? []);
  for (let k = 1; k < snapshots.length; k += 1) {
    const snap = snapshots[k] as Snapshot;
    for (const domain of snap.entries) {
      if (seen.has(domain)) continue;
      seen.add(domain);
      firstSeen += 1;
      const inserted = table.byDomain.get(domain)?.insertedAt ?? null;
      if (inserted === null) continue;
      withSourceTime += 1;
      const lag = snap.at - inserted;
      if (lag < 0) negative += 1;
      else lags.push(lag);
    }
  }
  lags.sort((a, b) => a - b);
  return {
    snapshots: snapshots.length,
    entriesFirstSeenAfterTheFirstSnapshot: firstSeen,
    withSourceInsertDate: withSourceTime,
    withoutSourceInsertDate: firstSeen - withSourceTime,
    firstSightBeforeSourceInsertDate: negative,
    lagMinutes: { n: lags.length, min: minutes(lags[0] ?? null), p50: minutes(percentile(lags, 0.5)), p90: minutes(percentile(lags, 0.9)), max: minutes(lags[lags.length - 1] ?? null) },
    note: 'Our first sight minus the source InsertDate. Bounded below by our download spacing and the source regeneration interval; not the source\'s detection latency.',
  };
}
