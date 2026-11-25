// T556 (local portion): the operator-only review CLI for quarantined listings.
//
// - A LOCAL Node script over an evaluation store (local D1 or node:sqlite)
//   whose files are outside every git work tree. No Worker route exists or is
//   added; nothing here listens on a socket.
// - The reviewer identity is the CONFIGURED owner identity
//   (AUTHORISED_REVIEWERS[0]); it is never taken from the command line.
// - Authentication, locally, is the operator's own OS account: only it can
//   read the evaluation directory. The hosted variant (wrangler remote binding,
//   the operator's Cloudflare credentials) is not authorised under local-first.
// - A rejection requires a reason. Escalation never decides (deadline.ts).
// - Listed values are SOURCE data, never user data; they are shown defanged.
//
// Usage (from server/):
//   node --experimental-strip-types staging/eval/review_cli.ts --d1 <dir> list
//   ... release <holdId>
//   ... reject <holdId> --reason "<why>"
//   ... escalate
//   (--sqlite <file> instead of --d1 <dir> for a node:sqlite store)

import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

import { MemoryAlertSink, type AlertSink } from '../../src/intel/alerts.ts';
import { AUTHORISED_REVIEWERS, decideHold } from '../../src/intel/review/decisions.ts';
import { escalateOverdueHolds } from '../../src/intel/review/deadline.ts';
import type { SqlDatabase } from '../../src/intel/store/db.ts';
import { enclosingWorkTree } from './storage.ts';
import { openLocalD1Store, openNodeSqliteStore, type EvalStore } from './stores.ts';
import { enterRestrictedEnvironment } from './isolation.ts';

/// The configured owner identity. Not an input.
export const CONFIGURED_REVIEWER = AUTHORISED_REVIEWERS[0] as string;

export const defang = (value: string) => value.replaceAll('.', '[.]');

export interface HoldRow {
  readonly holdId: number;
  readonly heldGen: number;
  readonly value: string;
  readonly category: string | null;
  readonly heldAt: string;
  readonly escalated: boolean;
  readonly decision: string;
}

export async function listHolds(db: SqlDatabase): Promise<HoldRow[]> {
  const rows = await db
    .prepare(
      `SELECT hold_id, held_gen, display_value, source_category, held_at, escalated_at, decision
         FROM held_listings WHERE withdrawn_gen IS NULL ORDER BY hold_id`,
    )
    .all<{ hold_id: number; held_gen: number; display_value: string; source_category: string | null; held_at: number; escalated_at: number | null; decision: string | null }>();
  return rows.results.map((r) => ({
    holdId: r.hold_id,
    heldGen: r.held_gen,
    value: defang(r.display_value),
    category: r.source_category,
    heldAt: new Date(r.held_at).toISOString(),
    escalated: r.escalated_at !== null,
    decision: r.decision ?? 'pending',
  }));
}

export type ReviewCommand =
  | { readonly kind: 'list' }
  | { readonly kind: 'release'; readonly holdId: number }
  | { readonly kind: 'reject'; readonly holdId: number; readonly reason: string }
  | { readonly kind: 'escalate' };

export function parseCommand(argv: readonly string[]): ReviewCommand | { readonly kind: 'usage'; readonly why: string } {
  const [verb, id] = argv;
  if (argv.some((a) => a === '--reviewer' || a.startsWith('--reviewer='))) {
    return { kind: 'usage', why: 'the reviewer is the configured owner identity and cannot be given' };
  }
  if (verb === 'list') return { kind: 'list' };
  if (verb === 'escalate') return { kind: 'escalate' };
  const holdId = Number(id);
  if ((verb === 'release' || verb === 'reject') && !Number.isInteger(holdId)) return { kind: 'usage', why: 'a numeric hold id is required' };
  if (verb === 'release') return { kind: 'release', holdId };
  if (verb === 'reject') {
    const i = argv.indexOf('--reason');
    const reason = i === -1 ? '' : (argv[i + 1] ?? '');
    return { kind: 'reject', holdId, reason };
  }
  return { kind: 'usage', why: 'commands: list | release <id> | reject <id> --reason "<why>" | escalate' };
}

export async function runReview(
  db: SqlDatabase,
  command: ReviewCommand,
  options: { readonly sourceId: string; readonly nowMs: number; readonly alerts: AlertSink },
): Promise<unknown> {
  switch (command.kind) {
    case 'list':
      return listHolds(db);
    case 'release':
      return { holdId: command.holdId, result: await decideHold(db, { holdId: command.holdId, decision: 'released', reviewer: CONFIGURED_REVIEWER, reason: null, nowMs: options.nowMs }) };
    case 'reject':
      return { holdId: command.holdId, result: await decideHold(db, { holdId: command.holdId, decision: 'rejected', reviewer: CONFIGURED_REVIEWER, reason: command.reason, nowMs: options.nowMs }) };
    case 'escalate':
      return { escalated: await escalateOverdueHolds(db, options.sourceId, options.nowMs, options.alerts) };
  }
}

if (process.argv[1] !== undefined && fileURLToPath(import.meta.url) === process.argv[1]) {
  // Drop every inherited variable not on the allow-list before anything else runs (isolation.ts).
  enterRestrictedEnvironment();
  const args = process.argv.slice(2);
  const d1 = args.indexOf('--d1');
  const sqlite = args.indexOf('--sqlite');
  const path = d1 !== -1 ? args[d1 + 1] : sqlite !== -1 ? args[sqlite + 1] : undefined;
  const rest = args.filter((_, i) => i !== d1 && i !== d1 + 1 && i !== sqlite && i !== sqlite + 1);
  const command = parseCommand(rest);
  if (path === undefined || command.kind === 'usage') {
    console.error(`usage: review_cli.ts (--d1 <dir> | --sqlite <file>) <command>${command.kind === 'usage' ? `\n${command.why}` : ''}`);
    process.exit(64);
  }
  const full = resolve(path);
  if (enclosingWorkTree(full) !== null) throw new Error('refusing a store inside a git work tree');
  const store: EvalStore = d1 !== -1 ? await openLocalD1Store(full) : openNodeSqliteStore(full);
  try {
    const out = await runReview(store.db, command, { sourceId: 'cert-pl-warning-list', nowMs: Date.now(), alerts: new MemoryAlertSink() });
    console.log(JSON.stringify(out, null, 2));
  } finally {
    await store.close();
  }
}
