// Diagnostic for the local-D1 ECONNABORTED crash (2026-11-25).
//
// EVIDENCE (the saved crash output): `TypeError: fetch failed`, cause
// `write ECONNABORTED`, thrown while undici was WRITING a request body
// (client-h1 writeIterable) from miniflare's dispatchFetch, inside
// MeteredD1.batch -> stageChanges -> runSync. It happened once, during a real
// 127k-entry run that overlapped a second miniflare instance; the same code
// then completed two scheduled cycles. So: intermittent, on the request-write
// side, not a SQL error.
//
// What miniflare does by design (miniflare 4, index.js ~122105): the pool to
// workerd closes idle sockets after 1 s ("before workerd's 5s idle timeout"),
// and headers/body timeouts are off. A keep-alive reuse race is therefore
// unlikely by construction; this tool tests rather than assumes.
//
// Hypotheses (A-D), each tested with SYNTHETIC rows only on a scratch local D1:
//   A  sustained load: many consecutive 500-statement batches
//   B  idle gaps between batches (keep-alive reuse races)
//   C  batch size / request-body size
//   D  a second miniflare instance running concurrently
//   E  ONE instance while every CPU core is saturated by unrelated work
//      (separates "two instances" from "CPU contention")
// It prints counts, durations and error codes. No indicator, no network, no
// credential. Usage:
//   node --experimental-strip-types staging/eval/d1_diagnostic.ts [--quick] [--only-e]

import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync, spawn } from 'node:child_process';
import { cpus } from 'node:os';

import { enterRestrictedEnvironment } from './isolation.ts';
import { evalDir } from './storage.ts';
import { openLocalD1Store, type EvalStore } from './stores.ts';

interface Outcome {
  readonly ok: number;
  readonly failed: number;
  readonly codes: Record<string, number>;
  readonly msTotal: number;
  readonly msMax: number;
}

const codeOf = (e: unknown): string => {
  const cause = (e as { cause?: { code?: string } })?.cause;
  return cause?.code ?? (e as { code?: string })?.code ?? (e as Error)?.message?.slice(0, 60) ?? 'unknown';
};

async function seed(store: EvalStore): Promise<void> {
  await store.exec('DROP TABLE IF EXISTS diag');
  await store.exec('CREATE TABLE diag (id INTEGER PRIMARY KEY, a TEXT, b BLOB, c TEXT, d INTEGER, e INTEGER)');
  for (const col of ['a', 'b', 'c', 'd', 'e']) await store.exec(`CREATE INDEX diag_${col} ON diag (${col})`);
}

let serial = 0;
function insertBatch(store: EvalStore, rows: number) {
  const stmts = [];
  for (let i = 0; i < rows; i += 1) {
    serial += 1;
    const blob = new Uint8Array(32).fill(serial % 251);
    stmts.push(
      store.db.prepare('INSERT INTO diag (a, b, c, d, e) VALUES (?, ?, ?, ?, ?)').bind(`host-${serial}.example.test`, blob, `category-${serial % 7}`, serial, serial % 13),
    );
  }
  return stmts;
}

async function run(store: EvalStore, batches: number, rows: number, gapMs: number): Promise<Outcome> {
  let ok = 0;
  let failed = 0;
  let msTotal = 0;
  let msMax = 0;
  const codes: Record<string, number> = {};
  for (let i = 0; i < batches; i += 1) {
    if (gapMs > 0 && i > 0) await new Promise((r) => setTimeout(r, gapMs));
    const t0 = performance.now();
    try {
      await store.db.batch(insertBatch(store, rows));
      ok += 1;
    } catch (error) {
      failed += 1;
      const code = codeOf(error);
      codes[code] = (codes[code] ?? 0) + 1;
    }
    const ms = performance.now() - t0;
    msTotal += ms;
    msMax = Math.max(msMax, ms);
  }
  store.take();
  return { ok, failed, codes, msTotal: Math.round(msTotal), msMax: Math.round(msMax) };
}

function workerdCount(): number {
  try {
    const out = execFileSync('tasklist', ['/FI', 'IMAGENAME eq workerd.exe', '/FO', 'CSV', '/NH'], { encoding: 'utf8' });
    return out.split('\n').filter((l) => l.toLowerCase().includes('workerd.exe')).length;
  } catch {
    return -1;
  }
}

/// Phase E: one instance, every core busy with unrelated child processes.
async function starved(root: string, quick: boolean): Promise<Outcome & { busyProcesses: number }> {
  const busy = Math.max(2, cpus().length);
  const children = Array.from({ length: busy }, () => spawn(process.execPath, ['-e', 'for(;;){}'], { stdio: 'ignore' }));
  try {
    const s = await openLocalD1Store(join(root, 'e'), { lockDir: join(root, 'lock-e') });
    await seed(s);
    const outcome = await run(s, quick ? 20 : 40, 500, 0);
    await s.close();
    return { ...outcome, busyProcesses: busy };
  } finally {
    for (const c of children) c.kill();
  }
}

export async function diagnose(quick: boolean, onlyE = false): Promise<Record<string, unknown>> {
  const root = evalDir('d1-diagnostic');
  rmSync(root, { recursive: true, force: true });
  mkdirSync(root, { recursive: true });
  const report: Record<string, unknown> = { note: 'SYNTHETIC rows on a scratch LOCAL D1. Local behaviour only.', quick, workerdBefore: workerdCount() };

  if (onlyE) {
    report.E_one_instance_all_cores_busy = await starved(root, quick);
    report.workerdAfter = workerdCount();
    return report;
  }
  const a = await openLocalD1Store(join(root, 'a'), { lockDir: join(root, 'lock-a') });
  await seed(a);
  report.A_sustained_500x_batches = await run(a, quick ? 30 : 120, 500, 0);
  report.B_idle_gaps = {} as Record<string, Outcome>;
  for (const gap of quick ? [900, 1100, 6000] : [500, 900, 1100, 2000, 4500, 5500, 7000, 15000]) {
    (report.B_idle_gaps as Record<string, Outcome>)[`gap_${gap}ms`] = await run(a, 4, 100, gap);
  }
  report.C_batch_sizes = {} as Record<string, Outcome>;
  for (const rows of quick ? [500, 2000] : [100, 500, 1000, 2000, 4000, 8000]) {
    (report.C_batch_sizes as Record<string, Outcome>)[`rows_${rows}`] = await run(a, 3, rows, 0);
  }
  report.workerdDuringA = workerdCount();

  // D: a second miniflare instance, doing sustained work concurrently.
  const b = await openLocalD1Store(join(root, 'b'), { lockDir: join(root, 'lock-b') });
  await seed(b);
  // The guard (local_d1_guard.ts): a second instance on the SAME lock is refused.
  let refused = false;
  try {
    await (await openLocalD1Store(join(root, 'c'), { lockDir: join(root, 'lock-a') })).close();
  } catch (error) {
    refused = (error as Error).name === 'LocalD1BusyError';
  }
  report.F_second_instance_refused_by_lock = refused;
  const [da, db] = await Promise.all([run(a, quick ? 20 : 60, 500, 0), run(b, quick ? 20 : 60, 500, 0)]);
  report.D_two_instances_concurrent = { first: da, second: db };
  report.workerdDuringD = workerdCount();
  await b.close();
  await a.close();
  report.E_one_instance_all_cores_busy = await starved(root, quick);
  report.workerdAfter = workerdCount();
  return report;
}

if (process.argv[1] !== undefined && fileURLToPath(import.meta.url) === process.argv[1]) {
  enterRestrictedEnvironment();
  const report = await diagnose(process.argv.includes('--quick'), process.argv.includes('--only-e'));
  const out = join(evalDir('d1-diagnostic'), 'report.json');
  writeFileSync(out, JSON.stringify(report, null, 2));
  console.log(JSON.stringify(report, null, 2));
}
