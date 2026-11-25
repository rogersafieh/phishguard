// A D1-shaped adapter over Node's built-in `node:sqlite`, for deterministic
// integrity tests of the intel store (plan A14: local evidence only; staging
// re-verifies in T551).
//
// What it models from D1:
//   - prepare / bind / all / first / run, and meta.changes / meta.last_row_id;
//   - batch() as ONE transaction (plan A1): all statements apply, or none;
//   - serialised execution (plan A4): each statement or batch runs atomically
//     with respect to other JS, because node:sqlite is synchronous.
// What it adds for tests:
//   - every statement or batch yields to the event loop first, so concurrent
//     jobs genuinely interleave between statements;
//   - `beforeExecute` hooks that can pause (to run another job), observe, or
//     throw — and `kill()`, after which every statement fails, simulating a
//     process that died mid-run without releasing anything.

import { DatabaseSync, type StatementSync } from 'node:sqlite';

import type { SqlDatabase, SqlResult, SqlStatement, SqlValue } from '../../../src/intel/store/db.ts';

export type BeforeExecute = (sqls: readonly string[]) => Promise<void> | void;

export class KilledError extends Error {
  constructor() {
    super('simulated process death');
    this.name = 'KilledError';
  }
}

const READS = /^\s*(SELECT|WITH)\b/i;

export class SqliteD1 implements SqlDatabase {
  readonly raw = new DatabaseSync(':memory:');
  /// Every SQL text executed, in order (statements of a batch included).
  readonly executed: string[] = [];
  beforeExecute: BeforeExecute | null = null;
  private dead = false;
  private readonly cache = new Map<string, StatementSync>();

  kill(): void {
    this.dead = true;
  }

  revive(): void {
    this.dead = false;
  }

  prepare(sql: string): SqlStatement {
    return new Statement(this, sql, []);
  }

  async batch(statements: SqlStatement[]): Promise<SqlResult<Record<string, unknown>>[]> {
    const list = statements as Statement[];
    await this.gate(list.map((s) => s.sql));
    this.raw.exec('BEGIN');
    try {
      const results = list.map((s) => this.execute(s.sql, s.values));
      this.raw.exec('COMMIT');
      return results as SqlResult<Record<string, unknown>>[];
    } catch (error) {
      this.raw.exec('ROLLBACK');
      throw error;
    }
  }

  /// Yields, runs hooks, and fails if the "process" has died.
  async gate(sqls: readonly string[]): Promise<void> {
    await new Promise<void>((resolve) => setImmediate(resolve));
    if (this.dead) throw new KilledError();
    if (this.beforeExecute !== null) await this.beforeExecute(sqls);
    if (this.dead) throw new KilledError();
    this.executed.push(...sqls);
  }

  execute(sql: string, values: readonly SqlValue[]): SqlResult<unknown> {
    let statement = this.cache.get(sql);
    if (statement === undefined) {
      statement = this.raw.prepare(sql);
      this.cache.set(sql, statement);
    }
    if (READS.test(sql)) {
      const results = statement.all(...values) as unknown[];
      return { results, meta: { changes: 0, last_row_id: 0 } };
    }
    const info = statement.run(...values);
    return {
      results: [],
      meta: { changes: Number(info.changes), last_row_id: Number(info.lastInsertRowid) },
    };
  }

  /// Direct, hook-free read for assertions.
  peek<T>(sql: string, ...values: SqlValue[]): T[] {
    return this.raw.prepare(sql).all(...values) as T[];
  }
}

class Statement implements SqlStatement {
  private readonly db: SqliteD1;
  readonly sql: string;
  readonly values: readonly SqlValue[];

  constructor(db: SqliteD1, sql: string, values: readonly SqlValue[]) {
    this.db = db;
    this.sql = sql;
    this.values = values;
  }

  bind(...values: SqlValue[]): SqlStatement {
    return new Statement(this.db, this.sql, values);
  }

  async all<T>(): Promise<SqlResult<T>> {
    await this.db.gate([this.sql]);
    return this.db.execute(this.sql, this.values) as SqlResult<T>;
  }

  async first<T>(): Promise<T | null> {
    const result = await this.all<T>();
    return result.results[0] ?? null;
  }

  async run(): Promise<SqlResult<unknown>> {
    await this.db.gate([this.sql]);
    return this.db.execute(this.sql, this.values);
  }
}
