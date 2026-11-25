// T558 (local portion): a scheduled CERT Polska evaluation sync, LOCAL ONLY.
//
// Each cycle:
//   1. the gated downloader (download_cert_pl.ts) fetches the v2 domains.txt —
//      it refuses without the licence gate and the owner's authorisation
//      marker, and enforces one download per 30 minutes (evaluationUseLimits);
//   2. the production runSync() ingests it into a PERSISTENT local store
//      (local D1 by default) in the isolated evaluation directory;
//   3. overdue holds are escalated (never decided);
//   4. one operational record is appended to scheduled-sync.log.jsonl:
//      source id, generation id, content hash, entry and change counts,
//      durations and error codes — the constitution's Logging allowance, and
//      nothing derived from any user. Alerts go to a local file sink.
//
// Why a Node scheduler and not the local Worker's /__scheduled handler: the
// local test Worker is deliberately synthetic-only and makes no outbound
// request (test/intel/staging_local.test.ts). A Cloudflare cron is option P
// only. The production wrangler.toml has no cron.
//
// The HMAC key is a random local key, created once in the evaluation
// directory (outside the repository). It is not a production key.
//
// Usage (from server/):
//   node --experimental-strip-types staging/eval/scheduled_sync.ts [--cycles 1] [--interval-min 30] [--backend local-d1|node-sqlite]

import { appendFileSync, existsSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

import type { AdminAlert, AlertSink } from '../../src/intel/alerts.ts';
import { importHmacKey, type Keyring } from '../../src/intel/crypto/keyring.ts';
import { licenceEntryFor } from '../../src/intel/register/licence_register.ts';
import { escalateOverdueHolds } from '../../src/intel/review/deadline.ts';
import { migrate } from '../../src/intel/store/schema.ts';
import { runSync, type SyncOutcome } from '../../src/intel/sync/run.ts';
import { ALLOWED_URLS, download, MIN_INTERVAL_MS, preflight, SOURCE_ID, type DownloadRecord } from './download_cert_pl.ts';
import { latestJsonSnapshot } from './corroboration_source.ts';
import { evalDescriptor } from './run_eval.ts';
import { evalDir } from './storage.ts';
import { openLocalD1Store, openNodeSqliteStore, type EvalStore } from './stores.ts';
import { enterRestrictedEnvironment } from './isolation.ts';
import { LocalD1TransportError } from './local_d1_guard.ts';

export const MIN_SCHEDULE_INTERVAL_MS = MIN_INTERVAL_MS;

/// The fields an operational record may carry. Anything else is dropped.
const OPERATIONAL_FIELDS = [
  'at', 'sourceId', 'cycle', 'download', 'httpStatus', 'bytes', 'contentSha256', 'lastModified',
  'outcome', 'generation', 'added', 'removed', 'held', 'withheld', 'withheldRemovals', 'incompleteReason', 'errorCode',
  'suspicion', 'observation', 'countedObservations', 'corroboration', 'requiresOperator',
  'escalated', 'downloadMs', 'syncMs', 'rowsRead', 'rowsWritten', 'dbBytes',
] as const;

export function operationalRecord(fields: Record<string, unknown>): Record<string, unknown> {
  return Object.fromEntries(Object.entries(fields).filter(([k]) => (OPERATIONAL_FIELDS as readonly string[]).includes(k)));
}

class FileAlertSink implements AlertSink {
  readonly path: string;
  constructor(path: string) {
    this.path = path;
  }
  emit(alert: AdminAlert): void {
    appendFileSync(this.path, `${JSON.stringify({ at: new Date().toISOString(), ...alert })}\n`);
  }
}

async function localKeyring(dir: string): Promise<Keyring> {
  const path = join(dir, 'scheduled-sync.hmac-key.json');
  if (!existsSync(path)) {
    const bytes = crypto.getRandomValues(new Uint8Array(32));
    writeFileSync(path, JSON.stringify({ version: 1, hex: Buffer.from(bytes).toString('hex') }), { mode: 0o600 });
  }
  const { version, hex } = JSON.parse(readFileSync(path, 'utf8')) as { version: number; hex: string };
  return { entries: [await importHmacKey(version, Uint8Array.from(Buffer.from(hex, 'hex')))] };
}

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

export async function runCycle(store: EvalStore, keyring: Keyring, alerts: AlertSink, cycle: number, dir: string): Promise<Record<string, unknown>> {
  const descriptor = evalDescriptor(SOURCE_ID, ALLOWED_URLS.txt);
  const t0 = performance.now();
  const record = await download('txt');
  const downloadMs = Math.round(performance.now() - t0);
  if ('ok' in record) {
    return operationalRecord({ at: new Date().toISOString(), sourceId: SOURCE_ID, cycle, download: 'refused', errorCode: record.reason });
  }
  const dl = record as DownloadRecord;
  const bytes = dl.file === null ? new Uint8Array() : readFileSync(dl.file);
  store.take();
  const t1 = performance.now();
  const outcome: SyncOutcome = await runSync({
    db: store.db,
    descriptor,
    licence: licenceEntryFor(SOURCE_ID),
    use: 'evaluation_sync',
    keyring,
    alerts,
    now: () => Date.now(),
    leaseTtlMs: 20 * 60 * 1000,
    // fetch() decompresses: a Content-Length then describes the compressed
    // body and cannot be compared with the bytes.
    fetchFeed: async () => ({ status: dl.status, bytes, declaredLength: dl.contentEncoding === null ? dl.declaredLength : null }),
    // A suspected mass delisting is corroborated from a JSON snapshot already on
    // disk: no extra download (corroboration_source.ts).
    corroboration: async () => latestJsonSnapshot(dir),
  });
  const syncMs = Math.round(performance.now() - t1);
  const counters = store.take();
  const escalated = await escalateOverdueHolds(store.db, SOURCE_ID, Date.now(), alerts);
  return operationalRecord({
    at: new Date().toISOString(),
    sourceId: SOURCE_ID,
    cycle,
    download: 'ok',
    httpStatus: dl.status,
    bytes: dl.bytes,
    contentSha256: dl.sha256,
    lastModified: dl.lastModified,
    outcome: outcome.kind,
    ...(outcome.kind === 'activated'
      ? { generation: outcome.generation, added: outcome.added, removed: outcome.removed, held: outcome.held, withheld: outcome.withheld, withheldRemovals: outcome.withheldRemovals, incompleteReason: outcome.incompleteReason }
      : {}),
    ...(outcome.kind === 'delisting_observed'
      ? { suspicion: outcome.suspicionId, observation: outcome.reason, countedObservations: outcome.countedObservations, corroboration: outcome.corroboration === null ? null : `${outcome.corroboration.status}:${outcome.corroboration.reason}`, requiresOperator: outcome.requiresOperator }
      : {}),
    ...(outcome.kind === 'failed' ? { errorCode: outcome.code } : {}),
    ...(outcome.kind === 'refused' ? { errorCode: outcome.reason } : {}),
    escalated,
    downloadMs,
    syncMs,
    rowsRead: counters.rowsRead,
    rowsWritten: counters.rowsWritten,
    dbBytes: await store.sizeBytes(),
  });
}

if (process.argv[1] !== undefined && fileURLToPath(import.meta.url) === process.argv[1]) {
  // Drop every inherited variable not on the allow-list before anything else runs (isolation.ts).
  enterRestrictedEnvironment();
  const args = process.argv.slice(2);
  const value = (name: string, fallback: string) => {
    const i = args.indexOf(name);
    return i === -1 ? fallback : (args[i + 1] ?? fallback);
  };
  const cycles = Number(value('--cycles', '1'));
  const intervalMs = Number(value('--interval-min', '30')) * 60 * 1000;
  const backend = value('--backend', 'local-d1');
  if (!(intervalMs >= MIN_SCHEDULE_INTERVAL_MS) || !Number.isInteger(cycles) || cycles < 1) {
    console.error('refusing: the interval must be at least 30 minutes (evaluationUseLimits), and cycles a positive integer');
    process.exit(64);
  }
  const dir = evalDir(SOURCE_ID);
  const open = async (): Promise<EvalStore> => (backend === 'node-sqlite'
    ? openNodeSqliteStore(join(dir, 'scheduled.eval.sqlite'))
    : openLocalD1Store(join(dir, 'scheduled-d1')));
  let store = await open();
  await migrate(store.db, 1);
  const keyring = await localKeyring(dir);
  const alerts = new FileAlertSink(join(dir, 'scheduled-sync.alerts.jsonl'));
  try {
    for (let cycle = 1; cycle <= cycles; cycle += 1) {
      // Wait for the downloader's own spacing rule instead of being refused.
      const pre = preflight('txt', Date.now());
      if (!pre.ok && pre.reason === 'too_soon') await sleep(pre.waitMs + 5_000);
      let line: Record<string, unknown>;
      try {
        line = await runCycle(store, keyring, alerts, cycle, dir);
      } catch (error) {
        if (!(error instanceof LocalD1TransportError)) throw error;
        // The sync is crash-safe: the active generation is untouched and the next
        // cycle recovers. Record it, reopen the local store, carry on.
        line = operationalRecord({ at: new Date().toISOString(), sourceId: SOURCE_ID, cycle, outcome: 'store_transport_error', errorCode: error.code });
        await store.close().catch(() => undefined);
        store = await open();
      }
      appendFileSync(join(dir, 'scheduled-sync.log.jsonl'), `${JSON.stringify(line)}\n`);
      console.log(JSON.stringify(line));
      if (cycle < cycles) await sleep(intervalMs);
    }
  } finally {
    await store.close();
  }
}
