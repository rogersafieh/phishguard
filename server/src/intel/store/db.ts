// The slice of the D1 API the intel store uses.
//
// D1Database satisfies these interfaces structurally, and so does the Node
// test adapter over `node:sqlite` (test/intel/support/sqlite_d1.ts). Keeping
// the store to this slice lets the integrity logic be exercised
// deterministically in Node and then re-checked against real local D1 inside
// workerd (test-workers/intel.spec.ts). Neither replaces staging evidence
// (plan A14, T551).

export type SqlValue = string | number | null;

export interface SqlMeta {
  readonly changes: number;
  readonly last_row_id: number;
}

export interface SqlResult<T> {
  readonly results: T[];
  readonly meta: SqlMeta;
}

export interface SqlStatement {
  bind(...values: SqlValue[]): SqlStatement;
  all<T = Record<string, unknown>>(): Promise<SqlResult<T>>;
  first<T = Record<string, unknown>>(): Promise<T | null>;
  run(): Promise<SqlResult<unknown>>;
}

export interface SqlDatabase {
  prepare(sql: string): SqlStatement;
  /// One transaction: all statements apply, or none do (plan A1).
  batch(statements: SqlStatement[]): Promise<SqlResult<Record<string, unknown>>[]>;
}
