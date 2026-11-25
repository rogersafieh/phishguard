// Gated evaluation download of the CERT Polska Warning List (T552).
//
// IT REFUSES, AND MAKES NO REQUEST, UNLESS ALL OF THESE HOLD:
//   1. the licence register allows `evaluation_sync` for cert-pl-warning-list
//      (final G4, effective G6, review date set and not passed);
//   2. specs/005-threat-intelligence/tasks.md records the owner's explicit
//      real-feed authorisation, as a line
//        REAL-FEED EVALUATION AUTHORISED BY OWNER ON YYYY-MM-DD
//      (written only when the owner actually gives it);
//   3. the URL is one of the exact documented v2 list URLs below;
//   4. the previous download was at least MIN_INTERVAL_MS ago
//      (evaluationUseLimits: by default one per 30 minutes);
//   5. the storage directory is outside every git work tree (storage.ts).
// It follows NO redirect, caps the size, sends no user data and a generic
// user-agent, and never contacts a listed domain: it downloads the list file
// and nothing else.
//
// Usage (from server/), only after the above are recorded:
//   node --experimental-strip-types staging/eval/download_cert_pl.ts [txt|json|csv]

import { createHash } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { licenceDecision, licenceEntryFor } from '../../src/intel/register/licence_register.ts';
import { evalDir } from './storage.ts';
import { enterRestrictedEnvironment } from './isolation.ts';

export const SOURCE_ID = 'cert-pl-warning-list';
/// As documented on https://cert.pl/en/warning-list/ (read 2026-11-25).
export const ALLOWED_URLS = Object.freeze({
  txt: 'https://hole.cert.pl/domains/v2/domains.txt',
  json: 'https://hole.cert.pl/domains/v2/domains.json',
  csv: 'https://hole.cert.pl/domains/v2/domains.csv',
});
export type FeedFormat = keyof typeof ALLOWED_URLS;
export const MIN_INTERVAL_MS = 30 * 60 * 1000;
export const MAX_BYTES = 64 * 1024 * 1024;
const USER_AGENT = 'phishguard-evaluation/0.1 (feed evaluation; no user data)';
const AUTH_MARKER = /^REAL-FEED EVALUATION AUTHORISED BY OWNER ON (\d{4}-\d{2}-\d{2})\s*$/m;
const TASKS = fileURLToPath(new URL('../../../specs/005-threat-intelligence/tasks.md', import.meta.url));

export type Refusal =
  | { readonly ok: false; readonly reason: 'licence'; readonly detail: string }
  | { readonly ok: false; readonly reason: 'no_owner_authorisation' }
  | { readonly ok: false; readonly reason: 'too_soon'; readonly waitMs: number }
  | { readonly ok: false; readonly reason: 'unknown_format' };

export interface Preflight {
  readonly ok: true;
  readonly url: string;
  readonly dir: string;
  readonly authorisedOn: string;
}

/// Every check that must pass before any network request. Pure apart from
/// reading tasks.md and the stamp file.
export function preflight(
  format: string,
  nowMs: number,
  options: { tasksMarkdown?: string; dir?: string } = {},
): Preflight | Refusal {
  if (!(format in ALLOWED_URLS)) return { ok: false, reason: 'unknown_format' };
  const licence = licenceDecision(licenceEntryFor(SOURCE_ID), 'evaluation_sync', nowMs);
  if (!licence.allowed) return { ok: false, reason: 'licence', detail: licence.reason };
  const tasks = options.tasksMarkdown ?? readFileSync(TASKS, 'utf8');
  const marker = AUTH_MARKER.exec(tasks);
  if (marker === null) return { ok: false, reason: 'no_owner_authorisation' };
  const dir = options.dir ?? evalDir(SOURCE_ID);
  const stamp = join(dir, 'last-download.json');
  if (existsSync(stamp)) {
    const last = (JSON.parse(readFileSync(stamp, 'utf8')) as { at: number }).at;
    if (nowMs - last < MIN_INTERVAL_MS) return { ok: false, reason: 'too_soon', waitMs: MIN_INTERVAL_MS - (nowMs - last) };
  }
  return { ok: true, url: ALLOWED_URLS[format as FeedFormat], dir, authorisedOn: marker[1] as string };
}

export interface DownloadRecord {
  readonly url: string;
  readonly at: number;
  readonly status: number;
  readonly bytes: number;
  readonly declaredLength: number | null;
  readonly sha256: string;
  readonly lastModified: string | null;
  readonly etag: string | null;
  readonly contentType: string | null;
  /// fetch() decompresses transparently, so when this is set, `declaredLength`
  /// is the COMPRESSED size and is not comparable with `bytes`.
  readonly contentEncoding: string | null;
  readonly file: string | null;
  readonly authorisedOn: string;
}

export async function download(format: string, nowMs = Date.now()): Promise<DownloadRecord | Refusal> {
  const pre = preflight(format, nowMs);
  if (!pre.ok) return pre;
  // Stamp BEFORE the request, so a crash can't cause a burst of retries.
  writeFileSync(join(pre.dir, 'last-download.json'), JSON.stringify({ at: nowMs }));
  const response = await fetch(pre.url, {
    redirect: 'manual',
    headers: { 'user-agent': USER_AGENT, accept: '*/*' },
  });
  const declared = response.headers.get('content-length');
  const base = {
    url: pre.url,
    at: nowMs,
    status: response.status,
    declaredLength: declared === null ? null : Number(declared),
    lastModified: response.headers.get('last-modified'),
    etag: response.headers.get('etag'),
    contentType: response.headers.get('content-type'),
    contentEncoding: response.headers.get('content-encoding'),
    authorisedOn: pre.authorisedOn,
  };
  if (response.status !== 200) {
    await response.body?.cancel();
    return { ...base, bytes: 0, sha256: '', file: null };
  }
  const chunks: Uint8Array[] = [];
  let total = 0;
  for await (const chunk of response.body as unknown as AsyncIterable<Uint8Array>) {
    total += chunk.byteLength;
    if (total > MAX_BYTES) throw new Error(`download exceeds ${MAX_BYTES} bytes; aborted`);
    chunks.push(chunk);
  }
  const bytes = Buffer.concat(chunks);
  const sha256 = createHash('sha256').update(bytes).digest('hex');
  const stamp = new Date(nowMs).toISOString().replace(/[:.]/g, '-');
  const file = join(pre.dir, `${stamp}.${format}`);
  writeFileSync(file, bytes);
  const record: DownloadRecord = { ...base, bytes: bytes.byteLength, sha256, file };
  writeFileSync(`${file}.meta.json`, JSON.stringify(record, null, 2));
  return record;
}

if (process.argv[1] !== undefined && fileURLToPath(import.meta.url) === process.argv[1]) {
  // Drop every inherited variable not on the allow-list before anything else runs (isolation.ts).
  enterRestrictedEnvironment();
  const result = await download(process.argv[2] ?? 'txt');
  // Only facts about the download are printed — never list contents.
  console.log(JSON.stringify(result, null, 2));
  if ('ok' in result) process.exitCode = 2;
}
