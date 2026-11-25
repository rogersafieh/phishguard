// T537: the reader query (plan §3.4). READ-ONLY (plan I8): this file contains
// SELECT statements only, and the lookup module imports nothing that writes
// (test/intel/boundaries.test.ts).
//
// ONE STATEMENT, ONE SNAPSHOT
// ---------------------------
// The active generation is resolved INSIDE the statement, so a reader can
// never combine one generation's pointer with another generation's rows. The
// statement also returns the generation it used.
//
// LONG HOSTNAMES
// --------------
// Keys are never dropped to fit the bound-parameter limit — a dropped key would
// be a silent false negative. When they exceed one statement's budget, they are
// split across statements in ONE batch (a transaction, plan A1), and every
// statement must report the same active generation, or the source is reported
// unavailable (plan A11).

import type { SqlDatabase } from '../store/db.ts';
import type { IncompleteReason, MatchType } from '../types.ts';

/// Bound keys per statement (D1 allows 100 bound parameters; each key is
/// bound twice).
export const KEYS_PER_STATEMENT = 45;

export interface SourceSnapshot {
  readonly activeGen: number | null;
  readonly fetchedAt: number | null;
  readonly sourcePublishedAt: number | null;
  readonly completeness: 'complete' | 'incomplete' | null;
  readonly incompleteReason: IncompleteReason | null;
  readonly lastSuccessAt: number | null;
  /// The HMAC key version the store's visible rows are keyed with.
  readonly keyVersion: number;
  readonly pendingHolds: number;
  readonly matches: readonly SnapshotMatch[];
}

export interface SnapshotMatch {
  readonly matchType: MatchType;
  readonly listedValue: string;
  readonly sourceCategory: string | null;
  readonly sourceListedAt: number | null;
  readonly firstObservedAt: number | null;
}

interface Row {
  active_gen: number | null;
  fetched_at: number | null;
  source_published_at: number | null;
  completeness: 'complete' | 'incomplete' | null;
  incomplete_reason: IncompleteReason | null;
  last_success_at: number | null;
  key_version: number;
  pending_holds: number;
  match_type: MatchType | null;
  display_value: string | null;
  source_category: string | null;
  source_listed_at: number | null;
  first_observed_at: number | null;
}

function readerSql(keyCount: number): string {
  const holes = Array.from({ length: keyCount }, () => '?').join(', ');
  return `
    SELECT c.active_gen, g.fetched_at, g.source_published_at, g.completeness, g.incomplete_reason,
           c.last_success_at, c.key_version,
           (SELECT COUNT(*) FROM hold_keys k JOIN held_listings h ON h.hold_id = k.hold_id
             WHERE k.key_hmac IN (${holes})
               AND h.held_gen <= c.active_gen
               AND (h.withdrawn_gen IS NULL OR h.withdrawn_gen > c.active_gen)
               AND h.decision IS NOT 'rejected'
               AND (h.materialised_gen IS NULL OR h.materialised_gen > c.active_gen)
           ) AS pending_holds,
           i.match_type, i.display_value, i.source_category, i.source_listed_at,
           o.first_observed_at
      FROM control c
      LEFT JOIN generations g ON g.gen_id = c.active_gen
      LEFT JOIN indicators i ON i.key_hmac IN (${holes})
                            AND i.added_gen <= c.active_gen
                            AND (i.removed_gen IS NULL OR i.removed_gen > c.active_gen)
      LEFT JOIN observations o ON o.match_type = i.match_type AND o.display_value = i.display_value
     WHERE c.singleton = 1`;
}

export class InconsistentSnapshotError extends Error {
  constructor() {
    super('reader statements disagreed on the active generation');
    this.name = 'InconsistentSnapshotError';
  }
}

/// Reads one source's state and matches for the given HMAC keys.
export async function readSnapshot(db: SqlDatabase, keys: readonly string[]): Promise<SourceSnapshot> {
  const chunks: string[][] = [];
  for (let i = 0; i < keys.length; i += KEYS_PER_STATEMENT) {
    chunks.push(keys.slice(i, i + KEYS_PER_STATEMENT));
  }
  if (chunks.length === 0) chunks.push([]);

  const statements = chunks.map((chunk) => db.prepare(readerSql(chunk.length)).bind(...chunk, ...chunk));
  // One result set per statement; with several, one batch = one transaction.
  const resultSets: Row[][] =
    statements.length === 1
      ? [(await statements[0]!.all<Row>()).results]
      : (await db.batch(statements)).map((result) => result.results as unknown as Row[]);

  const rows = resultSets.flat();
  const first = rows[0];
  if (first === undefined) throw new Error('intel store is not migrated');
  if (rows.some((row) => row.active_gen !== first.active_gen || row.key_version !== first.key_version)) {
    throw new InconsistentSnapshotError();
  }

  // Each statement counts pending holds over its own keys; every row of a
  // statement repeats that count, so take it once per statement.
  const pendingHolds = resultSets.reduce((sum, set) => sum + (set[0]?.pending_holds ?? 0), 0);

  const seen = new Set<string>();
  const matches: SnapshotMatch[] = [];
  for (const row of rows) {
    // A NULL category is a real match whose source publishes none; only the
    // NOT NULL columns tell a row with no indicator from one with no category.
    if (row.match_type === null || row.display_value === null) continue;
    const key = `${row.match_type}\u0000${row.display_value}`;
    if (seen.has(key)) continue;
    seen.add(key);
    matches.push({
      matchType: row.match_type,
      listedValue: row.display_value,
      sourceCategory: row.source_category,
      sourceListedAt: row.source_listed_at,
      firstObservedAt: row.first_observed_at,
    });
  }
  return {
    activeGen: first.active_gen,
    fetchedAt: first.fetched_at,
    sourcePublishedAt: first.source_published_at,
    completeness: first.completeness,
    incompleteReason: first.incomplete_reason,
    lastSuccessAt: first.last_success_at,
    keyVersion: first.key_version,
    pendingHolds,
    matches,
  };
}
