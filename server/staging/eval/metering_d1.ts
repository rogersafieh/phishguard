// A D1-shaped adapter over a FILE-backed node:sqlite database, for LOCAL
// staging measurements (Feature 005, T553 preparation). Unlike the test
// adapter, it has no hooks; instead it METERS writes.
//
// ROWS WRITTEN — D1's documented rule, applied locally
// ---------------------------------------------------
// Cloudflare's D1 pricing page (read 2026-11-25): "Indexes will add an
// additional written row when writes include the indexed column, as there are
// two rows written: one to the table itself, and one to the index."
// This adapter counts, per statement:
//   INSERT / DELETE : changes × (1 + every index on the table)
//   UPDATE          : changes × (1 + every index containing a SET column)
//   + 1 per AUTOINCREMENT insert (sqlite_sequence), counted conservatively.
// That is an ESTIMATE of hosted D1 billing from the schema, NOT a hosted
// measurement. `rowsReturned` is a LOWER BOUND on D1's "rows read", which
// counts every row scanned.

import { DatabaseSync, type StatementSync } from 'node:sqlite';

import type { SqlDatabase, SqlResult, SqlStatement, SqlValue } from '../../src/intel/store/db.ts';

const READS = /^\s*(SELECT|WITH)\b/i;
const WRITE = /^\s*(INSERT(?:\s+OR\s+\w+)?\s+INTO|UPDATE|DELETE\s+FROM)\s+(\w+)/i;

export interface Meter {
  statements: number;
  batches: number;
  rowsReturned: number;
  rowsChanged: number;
  /// Estimated D1 rows written, per table.
  rowsWrittenByTable: Record<string, number>;
}

export function emptyMeter(): Meter {
  return { statements: 0, batches: 0, rowsReturned: 0, rowsChanged: 0, rowsWrittenByTable: {} };
}

export function rowsWritten(meter: Meter): number {
  return Object.values(meter.rowsWrittenByTable).reduce((a, b) => a + b, 0);
}

export class MeteringD1 implements SqlDatabase {
  readonly raw: DatabaseSync;
  meter: Meter = emptyMeter();
  private readonly cache = new Map<string, StatementSync>();
  private readonly factors = new Map<string, number>();

  constructor(path: string) {
    this.raw = new DatabaseSync(path);
  }

  /// Returns the meter accumulated since the last call, and starts a new one.
  takeMeter(): Meter {
    const taken = this.meter;
    this.meter = emptyMeter();
    return taken;
  }

  prepare(sql: string): SqlStatement {
    return new Statement(this, sql, []);
  }

  async batch(statements: SqlStatement[]): Promise<SqlResult<Record<string, unknown>>[]> {
    const list = statements as Statement[];
    this.meter.batches += 1;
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

  execute(sql: string, values: readonly SqlValue[]): SqlResult<unknown> {
    let statement = this.cache.get(sql);
    if (statement === undefined) {
      statement = this.raw.prepare(sql);
      this.cache.set(sql, statement);
    }
    this.meter.statements += 1;
    if (READS.test(sql)) {
      const results = (statement.all(...values) as Record<string, unknown>[]).map((r) => ({ ...r }));
      this.meter.rowsReturned += results.length;
      return { results, meta: { changes: 0, last_row_id: 0 } };
    }
    const info = statement.run(...values);
    const changes = Number(info.changes);
    this.meter.rowsChanged += changes;
    const write = WRITE.exec(sql);
    if (write !== null && changes > 0) {
      const table = write[2] as string;
      const factor = this.factorFor(sql, write[1] as string, table);
      this.meter.rowsWrittenByTable[table] = (this.meter.rowsWrittenByTable[table] ?? 0) + changes * factor;
    }
    return { results: [], meta: { changes, last_row_id: Number(info.lastInsertRowid) } };
  }

  /// Bytes the database occupies (page_count × page_size).
  sizeBytes(): number {
    const pages = this.raw.prepare('PRAGMA page_count').get() as { page_count: number };
    const size = this.raw.prepare('PRAGMA page_size').get() as { page_size: number };
    return pages.page_count * size.page_size;
  }

  close(): void {
    this.raw.close();
  }

  private factorFor(sql: string, verb: string, table: string): number {
    const key = `${verb}|${table}|${/^update/i.test(verb) ? sql : ''}`;
    const cached = this.factors.get(key);
    if (cached !== undefined) return cached;
    const indexes = this.raw.prepare(`PRAGMA index_list(${table})`).all() as { name: string }[];
    let factor: number;
    if (/^update/i.test(verb)) {
      const set = /\bSET\b([\s\S]*?)\bWHERE\b/i.exec(sql)?.[1] ?? '';
      const columns = new Set([...set.matchAll(/(?:^|,)\s*(\w+)\s*=/g)].map((m) => m[1] as string));
      const touched = indexes.filter((index) => {
        const cols = this.raw.prepare(`PRAGMA index_info(${index.name})`).all() as { name: string }[];
        return cols.some((c) => columns.has(c.name));
      });
      factor = 1 + touched.length;
    } else {
      const autoincrement = /AUTOINCREMENT/i.test(
        (this.raw.prepare('SELECT sql FROM sqlite_master WHERE name = ?').get(table) as { sql: string } | undefined)
          ?.sql ?? '',
      );
      factor = 1 + indexes.length + (/^insert/i.test(verb) && autoincrement ? 1 : 0);
    }
    this.factors.set(key, factor);
    return factor;
  }
}

class Statement implements SqlStatement {
  private readonly db: MeteringD1;
  readonly sql: string;
  readonly values: readonly SqlValue[];

  constructor(db: MeteringD1, sql: string, values: readonly SqlValue[]) {
    this.db = db;
    this.sql = sql;
    this.values = values;
  }

  bind(...values: SqlValue[]): SqlStatement {
    return new Statement(this.db, this.sql, values);
  }

  async all<T>(): Promise<SqlResult<T>> {
    return this.db.execute(this.sql, this.values) as SqlResult<T>;
  }

  async first<T>(): Promise<T | null> {
    const result = await this.all<T>();
    return result.results[0] ?? null;
  }

  async run(): Promise<SqlResult<unknown>> {
    return this.db.execute(this.sql, this.values);
  }
}
