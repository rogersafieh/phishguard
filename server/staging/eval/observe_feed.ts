// Longitudinal feed observation (T552/T553; owner instruction 2026-11-25:
// "continue authorised feed observations under the existing licence and
// download limits to establish real churn and mass-change thresholds").
//
// WHAT IT DOES. Repeatedly downloads the lightweight TXT list through the
// GATED downloader (licence gate + owner marker + 30 minutes between ANY two
// downloads + isolated storage), and after each download appends ONE counts-only
// record to observations.jsonl: how many entries, how many were added and
// removed since the previous TXT snapshot, the spacing, and the source's own
// Last-Modified. At the end it can fetch the JSON ONCE (it carries the source's
// own InsertDate/DeleteDate per entry), inside the same combined cadence.
//
// WHAT IT NEVER DOES. No database, no sync. It never prints, stores or logs an
// entry value in the observation log: the snapshots live in the isolated
// evaluation directory (outside the work tree) exactly as downloaded, and
// every number comes from set arithmetic on them. It never visits or resolves
// a listed domain.
//
// HONESTY. These are observations over the window actually observed. A record
// is one interval; nothing here is extrapolated to "a day" (analyse_observations.ts
// reports the span and the number of intervals beside every figure).
//
// Usage:
//   node --experimental-strip-types staging/eval/observe_feed.ts [--cycles 12] [--interval-min 30] [--json-at-end]

import { appendFileSync, existsSync, readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { download, MIN_INTERVAL_MS, preflight, SOURCE_ID, type DownloadRecord } from './download_cert_pl.ts';
import { enterRestrictedEnvironment } from './isolation.ts';
import { evalDir } from './storage.ts';

export const MIN_OBSERVATION_INTERVAL_MS = MIN_INTERVAL_MS;

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

/// The lines of a TXT snapshot, as a set. Never printed.
export function entriesOf(bytes: Uint8Array): Set<string> {
  return new Set(
    new TextDecoder()
      .decode(bytes)
      .split('\n')
      .map((l) => l.trim())
      .filter((l) => l !== '' && !l.startsWith('#')),
  );
}

export interface IntervalCounts {
  readonly entries: number;
  readonly added: number;
  readonly removed: number;
}

export function diffCounts(previous: ReadonlySet<string> | null, current: ReadonlySet<string>): IntervalCounts {
  if (previous === null) return { entries: current.size, added: 0, removed: 0 };
  let added = 0;
  for (const value of current) if (!previous.has(value)) added += 1;
  let removed = 0;
  for (const value of previous) if (!current.has(value)) removed += 1;
  return { entries: current.size, added, removed };
}

/// Fields an observation record may carry. Anything else is dropped.
const FIELDS = [
  'at', 'sourceId', 'format', 'httpStatus', 'bytes', 'sha256', 'lastModified', 'entries',
  'addedSincePrevious', 'removedSincePrevious', 'minutesSincePrevious', 'sameContentAsPrevious',
  'sourceRegeneratedSincePrevious', 'note',
] as const;

export function observationRecord(fields: Record<string, unknown>): Record<string, unknown> {
  return Object.fromEntries(Object.entries(fields).filter(([k]) => (FIELDS as readonly string[]).includes(k)));
}

interface SnapshotMeta {
  readonly at: number;
  readonly file: string | null;
}

/// The most recent TXT snapshot on disk (by its stamp file), or null.
export function latestTxtSnapshot(dir: string, beforeFile?: string | null): { bytes: Uint8Array; at: number; lastModified: string | null } | null {
  const metas = readdirSync(dir)
    .filter((n) => n.endsWith('.txt.meta.json'))
    .sort();
  for (let i = metas.length - 1; i >= 0; i -= 1) {
    const meta = JSON.parse(readFileSync(join(dir, metas[i] as string), 'utf8')) as SnapshotMeta & { lastModified: string | null };
    if (meta.file === null || meta.file === beforeFile || !existsSync(meta.file)) continue;
    return { bytes: readFileSync(meta.file), at: meta.at, lastModified: meta.lastModified };
  }
  return null;
}

export async function observeOnce(dir: string, format: 'txt' | 'json'): Promise<Record<string, unknown>> {
  const previous = format === 'txt' ? latestTxtSnapshot(dir) : null;
  const record = await download(format);
  if ('ok' in record) return observationRecord({ at: new Date().toISOString(), sourceId: SOURCE_ID, format, note: `refused: ${record.reason}` });
  const dl = record as DownloadRecord;
  const base = {
    at: new Date(dl.at).toISOString(),
    sourceId: SOURCE_ID,
    format,
    httpStatus: dl.status,
    bytes: dl.bytes,
    sha256: dl.sha256,
    lastModified: dl.lastModified,
  };
  if (format !== 'txt' || dl.file === null || dl.status !== 200) return observationRecord(base);
  const current = entriesOf(readFileSync(dl.file));
  const prevSet = previous === null ? null : entriesOf(previous.bytes);
  const counts = diffCounts(prevSet, current);
  return observationRecord({
    ...base,
    entries: counts.entries,
    addedSincePrevious: previous === null ? null : counts.added,
    removedSincePrevious: previous === null ? null : counts.removed,
    minutesSincePrevious: previous === null ? null : Math.round(((dl.at - previous.at) / 60000) * 10) / 10,
    sameContentAsPrevious: previous === null ? null : counts.added === 0 && counts.removed === 0,
    sourceRegeneratedSincePrevious: previous === null ? null : previous.lastModified !== dl.lastModified,
  });
}

if (process.argv[1] !== undefined && fileURLToPath(import.meta.url) === process.argv[1]) {
  enterRestrictedEnvironment();
  const args = process.argv.slice(2);
  const value = (name: string, fallback: string) => {
    const i = args.indexOf(name);
    return i === -1 ? fallback : (args[i + 1] ?? fallback);
  };
  const cycles = Number(value('--cycles', '12'));
  const intervalMs = Number(value('--interval-min', '30')) * 60 * 1000;
  if (!(intervalMs >= MIN_OBSERVATION_INTERVAL_MS) || !Number.isInteger(cycles) || cycles < 1) {
    console.error('refusing: the interval must be at least 30 minutes (evaluationUseLimits), and cycles a positive integer');
    process.exit(64);
  }
  const dir = evalDir(SOURCE_ID);
  const log = join(dir, 'observations.jsonl');
  const emit = (record: Record<string, unknown>) => {
    appendFileSync(log, `${JSON.stringify(record)}\n`);
    console.log(JSON.stringify(record));
  };
  const wait = async () => {
    const pre = preflight('txt', Date.now());
    if (!pre.ok && pre.reason === 'too_soon') await sleep(pre.waitMs + 5_000);
  };
  for (let cycle = 1; cycle <= cycles; cycle += 1) {
    await wait();
    emit(await observeOnce(dir, 'txt'));
    if (cycle < cycles) await sleep(intervalMs);
  }
  if (args.includes('--json-at-end')) {
    // One JSON, after the window, so every entry first seen in the window can be matched to the source's own InsertDate.
    await sleep(MIN_OBSERVATION_INTERVAL_MS);
    await wait();
    emit(await observeOnce(dir, 'json'));
  }
}
