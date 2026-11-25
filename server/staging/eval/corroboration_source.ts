// The JSON corroboration input for a LOCAL evaluation sync (plan §4.7.2).
//
// NO NETWORK ACCESS. It reads the newest JSON snapshot that the gated
// downloader (`download_cert_pl.ts json`) already saved, so
// corroboration never spends a download of its own: the operator fetches the
// JSON inside the combined cadence (one download per 30 minutes, any format)
// when a suspicion is waiting for it. The snapshot's age is then judged by
// the corroboration rule itself (json_stale, json_not_contemporaneous,
// json_predates_suspicion, json_frozen), never assumed fresh.
//
// The publication time is the HTTP Last-Modified the source sent. With no
// Last-Modified the snapshot is UNDATED, and the rule refuses it: a download
// time is never used as a publication time.

import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

import { parseListingJson } from '../../src/intel/eval/listing_times.ts';
import type { CorroborationSnapshot } from '../../src/intel/sync/delisting.ts';

interface SnapshotMeta {
  readonly at: number;
  readonly lastModified: string | null;
  readonly sha256: string;
  readonly file: string;
}

export function latestJsonSnapshot(dir: string): CorroborationSnapshot | null {
  if (!existsSync(dir)) return null;
  const metas = readdirSync(dir)
    .filter((name) => name.endsWith('.json.meta.json'))
    .map((name) => JSON.parse(readFileSync(join(dir, name), 'utf8')) as SnapshotMeta)
    .filter((m) => typeof m.at === 'number' && typeof m.sha256 === 'string')
    .sort((a, b) => b.at - a.at);
  const meta = metas[0];
  if (meta === undefined) return null;
  const path = existsSync(meta.file) ? meta.file : join(dir, meta.file.split(/[\\/]/).pop() ?? '');
  if (!existsSync(path)) return null;
  const table = parseListingJson(readFileSync(path));
  const published = meta.lastModified === null ? Number.NaN : Date.parse(meta.lastModified);
  return {
    fetchedAt: meta.at,
    publishedAt: Number.isFinite(published) ? published : null,
    contentSha256: meta.sha256,
    records: table.byDomain,
  };
}
