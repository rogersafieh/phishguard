// Analyses the feed observations the observer has collected (counts only).
//
// Reads the isolated evaluation directory: every TXT snapshot, the latest JSON,
// and observations.jsonl. Prints the OBSERVED window and its numbers, never a
// listed value. Nothing is extrapolated:
//   - every figure is per interval, beside the span and the interval count;
//   - NO daily or monthly rate is derived from a short window;
//   - provisional mass-change thresholds are proposed ONLY when the span reaches
//     MIN_SPAN_FOR_THRESHOLDS_MS, and are labelled provisional until G7.
//
// Usage: node --experimental-strip-types staging/eval/analyse_observations.ts

import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { ingestionLag, parseListingJson, type Snapshot } from '../../src/intel/eval/listing_times.ts';
import { enterRestrictedEnvironment } from './isolation.ts';
import { entriesOf } from './observe_feed.ts';
import { SOURCE_ID } from './download_cert_pl.ts';
import { evalDir } from './storage.ts';

const DAY = 24 * 60 * 60 * 1000;
export const MIN_SPAN_FOR_THRESHOLDS_MS = 7 * DAY;

const pct = (sorted: readonly number[], p: number) => (sorted.length === 0 ? null : (sorted[Math.min(sorted.length - 1, Math.floor(p * sorted.length))] as number));
const round = (x: number | null, d = 4) => (x === null ? null : Math.round(x * 10 ** d) / 10 ** d);

export interface IntervalStat {
  readonly spacingMinutes: number;
  readonly addedFraction: number;
  readonly removedFraction: number;
  readonly added: number;
  readonly removed: number;
  readonly changed: boolean;
}

export function intervalStats(snapshots: readonly Snapshot[]): IntervalStat[] {
  const out: IntervalStat[] = [];
  for (let k = 1; k < snapshots.length; k += 1) {
    const prev = snapshots[k - 1] as Snapshot;
    const cur = snapshots[k] as Snapshot;
    let added = 0;
    for (const v of cur.entries) if (!prev.entries.has(v)) added += 1;
    let removed = 0;
    for (const v of prev.entries) if (!cur.entries.has(v)) removed += 1;
    out.push({ spacingMinutes: Math.round(((cur.at - prev.at) / 60000) * 10) / 10, addedFraction: added / prev.entries.size, removedFraction: removed / prev.entries.size, added, removed, changed: added + removed > 0 });
  }
  return out;
}

function summarise(values: readonly number[]) {
  const s = [...values].sort((a, b) => a - b);
  return { n: s.length, min: round(s[0] ?? null), p50: round(pct(s, 0.5)), p90: round(pct(s, 0.9)), max: round(s[s.length - 1] ?? null) };
}

export function analyse(snapshots: readonly Snapshot[], jsonBytes: Uint8Array | null) {
  const stats = intervalStats(snapshots);
  const spanMs = snapshots.length < 2 ? 0 : (snapshots[snapshots.length - 1] as Snapshot).at - (snapshots[0] as Snapshot).at;
  const report: Record<string, unknown> = {
    note: 'OBSERVED WINDOW ONLY. Per-interval figures beside the span. No daily or monthly rate is derived; initial and longitudinal measurements are reported apart.',
    snapshots: snapshots.length,
    firstSnapshotAt: snapshots[0] ? new Date(snapshots[0].at).toISOString() : null,
    lastSnapshotAt: snapshots.length > 0 ? new Date((snapshots[snapshots.length - 1] as Snapshot).at).toISOString() : null,
    observedSpanHours: Math.round((spanMs / 3600000) * 10) / 10,
    intervals: stats.length,
    intervalsWithAnyChange: stats.filter((s) => s.changed).length,
    spacingMinutes: summarise(stats.map((s) => s.spacingMinutes)),
    addedPerInterval: summarise(stats.map((s) => s.added)),
    removedPerInterval: summarise(stats.map((s) => s.removed)),
    addedFractionOfList: summarise(stats.map((s) => s.addedFraction)),
    removedFractionOfList: summarise(stats.map((s) => s.removedFraction)),
    entries: summarise(snapshots.map((s) => s.entries.size)),
    longestIntervalMinutes: stats.length === 0 ? null : Math.max(...stats.map((s) => s.spacingMinutes)),
  };
  report.provisionalThresholds =
    spanMs >= MIN_SPAN_FOR_THRESHOLDS_MS
      ? {
          status: 'PROVISIONAL, for owner review; frozen only at G7',
          maxRemovalRatio_R: 'at least 10 x the worst observed removed fraction of an interval, and never below 0.02',
          maxAdditionRatio_A: 'at least 10 x the worst observed added fraction of an interval, and never below 0.02',
          worstObservedRemovedFraction: round(Math.max(...stats.map((s) => s.removedFraction))),
          worstObservedAddedFraction: round(Math.max(...stats.map((s) => s.addedFraction))),
        }
      : {
          status: 'NOT PROPOSED',
          reason: `the observed span (${Math.round((spanMs / DAY) * 100) / 100} days) is below the ${MIN_SPAN_FOR_THRESHOLDS_MS / DAY} days needed; a short window cannot show weekly or campaign-driven bursts`,
        };
  if (jsonBytes !== null) {
    const table = parseListingJson(jsonBytes);
    report.listingJson = table.counts;
    report.ingestionLag = ingestionLag(snapshots, table);
  } else report.listingJson = 'none downloaded yet';
  return report;
}

export function loadSnapshots(dir: string): Snapshot[] {
  return readdirSync(dir)
    .filter((n) => n.endsWith('.txt.meta.json'))
    .sort()
    .map((n) => JSON.parse(readFileSync(join(dir, n), 'utf8')) as { at: number; file: string | null; httpStatus?: number })
    .filter((m) => m.file !== null && existsSync(m.file))
    .map((m) => ({ at: m.at, entries: entriesOf(readFileSync(m.file as string)) }));
}

export function latestJson(dir: string): { bytes: Uint8Array; at: number } | null {
  const metas = readdirSync(dir).filter((n) => n.endsWith('.json.meta.json') && !n.startsWith('last-')).sort();
  for (let i = metas.length - 1; i >= 0; i -= 1) {
    const m = JSON.parse(readFileSync(join(dir, metas[i] as string), 'utf8')) as { at: number; file: string | null };
    if (m.file !== null && existsSync(m.file)) return { bytes: readFileSync(m.file), at: m.at };
  }
  return null;
}

if (process.argv[1] !== undefined && fileURLToPath(import.meta.url) === process.argv[1]) {
  enterRestrictedEnvironment();
  const dir = evalDir(SOURCE_ID);
  const json = latestJson(dir);
  const report = analyse(loadSnapshots(dir), json === null ? null : json.bytes);
  console.log(JSON.stringify(report, null, 2));
}
