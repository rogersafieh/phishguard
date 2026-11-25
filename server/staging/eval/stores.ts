// Evaluation stores: the same intel store code, measured on two local backends.
//
//   node-sqlite  A file-backed node:sqlite database (metering_d1.ts). Rows
//                written are ESTIMATED from the documented D1 index rule; rows
//                read are a LOWER BOUND (rows returned).
//   local-d1     A real LOCAL D1 database: miniflare's D1, running in workerd,
//                reached through wrangler's getPlatformProxy() with remote
//                bindings OFF. Rows read and written are D1's OWN counters
//                (`meta.rows_read`, `meta.rows_written`), MEASURED locally.
//
// Neither is hosted D1. A local measurement is never presented as hosted
// Cloudflare behaviour (owner instruction, 2026-11-25).
//
// Both support simulated process death (`dieAt`): the first statement
// matching the pattern throws, and so does every statement after it until
// `revive()`. A batch containing a matching statement throws before anything
// is sent, so nothing in it applies, exactly as a crash before commit.

import { statSync } from 'node:fs';
import { join } from 'node:path';

import type { SqlDatabase, SqlResult, SqlStatement, SqlValue } from '../../src/intel/store/db.ts';
import { assertOnlyStagingBindings, restrictedEnvironment, STAGING_CONFIG, STAGING_ENV_FILE } from './isolation.ts';
import { acquireD1Lock, classify } from './local_d1_guard.ts';
import { MeteringD1, rowsWritten } from './metering_d1.ts';
import { defaultEvalRoot, enclosingWorkTree } from './storage.ts';

export interface Counters {
  statements: number;
  batches: number;
  rowsRead: number;
  rowsWritten: number;
  /// Sum of D1's own `meta.duration` (SQL execution time), local D1 only.
  d1SqlMs: number;
  rowsWrittenByTable?: Record<string, number>;
}

export interface Basis {
  readonly backend: 'node-sqlite' | 'local-d1';
  readonly rowsWritten: string;
  readonly rowsRead: string;
  readonly cpu: string;
}

export interface EvalStore {
  readonly db: SqlDatabase;
  readonly basis: Basis;
  /// Counters since the last call; starts new ones.
  take(): Counters;
  sizeBytes(): Promise<number>;
  dieAt(pattern: RegExp | null): void;
  revive(): void;
  /// Operator queries, outside metering.
  one<T>(sql: string): Promise<T | null>;
  exec(sql: string): Promise<void>;
  close(): Promise<void>;
}

const zero = (): Counters => ({ statements: 0, batches: 0, rowsRead: 0, rowsWritten: 0, d1SqlMs: 0 });

// ---------------------------------------------------------------------------
// node:sqlite

class DyingSqlite extends MeteringD1 {
  pattern: RegExp | null = null;
  dead = false;
  override execute(sql: string, values: readonly SqlValue[]) {
    if (this.dead || (this.pattern !== null && this.pattern.test(sql))) {
      this.dead = true;
      throw new Error('simulated process death');
    }
    return super.execute(sql, values);
  }
}

export function openNodeSqliteStore(path: string): EvalStore {
  const db = new DyingSqlite(path);
  return {
    db,
    basis: {
      backend: 'node-sqlite',
      rowsWritten: 'ESTIMATED from the documented D1 index rule (metering_d1.ts)',
      rowsRead: 'LOWER BOUND: rows returned, not rows scanned',
      cpu: 'Node process CPU, including SQLite (in-process)',
    },
    take() {
      const m = db.takeMeter();
      return {
        statements: m.statements,
        batches: m.batches,
        rowsRead: m.rowsReturned,
        rowsWritten: rowsWritten(m),
        d1SqlMs: 0,
        rowsWrittenByTable: m.rowsWrittenByTable,
      };
    },
    async sizeBytes() {
      return db.sizeBytes();
    },
    dieAt(pattern) {
      db.pattern = pattern;
    },
    revive() {
      db.dead = false;
      db.pattern = null;
    },
    async one<T>(sql: string) {
      return (db.raw.prepare(sql).get() as T | undefined) ?? null;
    },
    async exec(sql) {
      db.raw.exec(sql);
    },
    async close() {
      db.close();
    },
  };
}

// ---------------------------------------------------------------------------
// Local D1 (miniflare, via getPlatformProxy)

interface D1Meta {
  readonly changes?: number;
  readonly last_row_id?: number;
  readonly rows_read?: number;
  readonly rows_written?: number;
  readonly duration?: number;
  readonly size_after?: number;
}
interface D1Result<T> {
  readonly results: T[];
  readonly meta: D1Meta;
}
interface D1Stmt {
  bind(...values: SqlValue[]): D1Stmt;
  all<T>(): Promise<D1Result<T>>;
  run(): Promise<D1Result<unknown>>;
}
interface D1Like {
  prepare(sql: string): D1Stmt;
  batch(statements: D1Stmt[]): Promise<D1Result<Record<string, unknown>>[]>;
}

class MeteredD1 implements SqlDatabase {
  counters = zero();
  pattern: RegExp | null = null;
  dead = false;
  lastSize = 0;
  readonly inner: D1Like;
  constructor(inner: D1Like) {
    this.inner = inner;
  }
  check(sql: string): void {
    if (this.dead || (this.pattern !== null && this.pattern.test(sql))) {
      this.dead = true;
      throw new Error('simulated process death');
    }
  }
  add(meta: D1Meta): void {
    this.counters.statements += 1;
    this.counters.rowsRead += meta.rows_read ?? 0;
    this.counters.rowsWritten += meta.rows_written ?? 0;
    this.counters.d1SqlMs += meta.duration ?? 0;
    if (typeof meta.size_after === 'number') this.lastSize = meta.size_after;
  }
  prepare(sql: string): SqlStatement {
    return new MeteredStmt(this, sql, this.inner.prepare(sql));
  }
  async batch(statements: SqlStatement[]): Promise<SqlResult<Record<string, unknown>>[]> {
    const list = statements as MeteredStmt[];
    for (const s of list) this.check(s.sql);
    this.counters.batches += 1;
    let results: D1Result<Record<string, unknown>>[];
    try {
      results = await this.inner.batch(list.map((s) => s.inner));
    } catch (error) {
      throw classify(error, 'batch');
    }
    for (const r of results) this.add(r.meta);
    return results.map((r) => ({ results: r.results, meta: { changes: r.meta.changes ?? 0, last_row_id: r.meta.last_row_id ?? 0 } }));
  }
}

class MeteredStmt implements SqlStatement {
  readonly db: MeteredD1;
  readonly sql: string;
  readonly inner: D1Stmt;
  constructor(db: MeteredD1, sql: string, inner: D1Stmt) {
    this.db = db;
    this.sql = sql;
    this.inner = inner;
  }
  bind(...values: SqlValue[]): SqlStatement {
    return new MeteredStmt(this.db, this.sql, this.inner.bind(...values));
  }
  async all<T>(): Promise<SqlResult<T>> {
    this.db.check(this.sql);
    let r: D1Result<T>;
    try {
      r = await this.inner.all<T>();
    } catch (error) {
      throw classify(error, 'all');
    }
    this.db.add(r.meta);
    return { results: r.results, meta: { changes: r.meta.changes ?? 0, last_row_id: r.meta.last_row_id ?? 0 } };
  }
  async first<T>(): Promise<T | null> {
    const r = await this.all<T>();
    return r.results[0] ?? null;
  }
  async run(): Promise<SqlResult<unknown>> {
    this.db.check(this.sql);
    let r: D1Result<unknown>;
    try {
      r = await this.inner.run();
    } catch (error) {
      throw classify(error, 'run');
    }
    this.db.add(r.meta);
    return { results: [], meta: { changes: r.meta.changes ?? 0, last_row_id: r.meta.last_row_id ?? 0 } };
  }
}

export interface LocalD1Options {
  /// Test seam: a different staging config. Defaults to staging/env/wrangler.toml,
  /// a DEDICATED directory that holds no .dev.vars (isolation.ts).
  readonly configPath?: string;
  /// Test seam: the explicit env file. Defaults to staging/env/staging.env (empty).
  readonly envFile?: string;
  /// Test seam: the process environment to restrict. Defaults to process.env.
  readonly env?: NodeJS.ProcessEnv;
  /// Where the one-instance lock lives. Defaults to the evaluation root.
  readonly lockDir?: string;
  /// How long to wait for another local D1 instance to finish. Default 0: fail fast.
  readonly lockWaitMs?: number;
}

/// Opens the staging config's D1 binding as a LOCAL database whose files live
/// in `persistDir`, which must be outside every git work tree.
/// Remote bindings are disabled: nothing reaches a Cloudflare account.
///
/// Isolation (isolation.ts): a dedicated config directory, an explicit empty
/// env file (a NON-empty envFiles list is what switches wrangler's .dev.vars
/// lookup off; an empty one did not), a restricted process environment while
/// the proxy starts, and a check that the proxy exposes only the declared
/// bindings. A foreign binding closes the proxy and throws.
///
/// ONE local D1 instance at a time (local_d1_guard.ts): two at once reproduced
/// the ECONNRESET/ECONNABORTED failure; one never did.
export async function openLocalD1Store(persistDir: string, options: LocalD1Options = {}): Promise<EvalStore> {
  if (enclosingWorkTree(persistDir) !== null) throw new Error('refusing a local D1 directory inside a git work tree');
  const lock = await acquireD1Lock(options.lockDir ?? defaultEvalRoot(), options.lockWaitMs ?? 0);
  try {
    return await openLocked(persistDir, options, lock);
  } catch (error) {
    lock.release();
    throw error;
  }
}

async function openLocked(persistDir: string, options: LocalD1Options, lock: { release(): void }): Promise<EvalStore> {
  const { getPlatformProxy } = await import('wrangler');
  const saved = process.env;
  process.env = restrictedEnvironment(options.env ?? saved);
  let proxy: Awaited<ReturnType<typeof getPlatformProxy<Record<string, unknown>>>>;
  try {
    proxy = await getPlatformProxy<Record<string, unknown>>({
      configPath: options.configPath ?? STAGING_CONFIG,
      persist: { path: persistDir },
      remoteBindings: false,
      envFiles: [options.envFile ?? STAGING_ENV_FILE],
    });
  } finally {
    process.env = saved;
  }
  try {
    assertOnlyStagingBindings(Object.keys(proxy.env));
  } catch (error) {
    await proxy.dispose();
    throw error;
  }
  const raw = proxy.env.INTEL_LOCAL_DB as D1Like;
  const db = new MeteredD1(raw);
  return {
    db,
    basis: {
      backend: 'local-d1',
      rowsWritten: "MEASURED locally: D1's own meta.rows_written (miniflare D1 in workerd). Not hosted D1",
      rowsRead: "MEASURED locally: D1's own meta.rows_read. Not hosted D1",
      cpu: "Node process CPU only: parsing, validation, HMAC and RPC. SQL runs in the workerd child process; d1SqlMs sums D1's own meta.duration",
    },
    take() {
      const c = db.counters;
      db.counters = zero();
      return c;
    },
    async sizeBytes() {
      const r = await raw.prepare('SELECT 1 AS one').all<{ one: number }>();
      if (typeof r.meta.size_after === 'number') return r.meta.size_after;
      return db.lastSize || directorySize(join(persistDir, 'v3', 'd1'));
    },
    dieAt(pattern) {
      db.pattern = pattern;
    },
    revive() {
      db.dead = false;
      db.pattern = null;
    },
    async one<T>(sql: string) {
      const r = await raw.prepare(sql).all<T>();
      return r.results[0] ?? null;
    },
    async exec(sql) {
      await raw.prepare(sql).run();
    },
    async close() {
      try {
        await proxy.dispose();
      } finally {
        lock.release();
      }
    },
  };
}

function directorySize(path: string): number {
  try {
    return statSync(path).size;
  } catch {
    return 0;
  }
}
