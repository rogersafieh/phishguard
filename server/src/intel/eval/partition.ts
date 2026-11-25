// T523: campaign-separated, time-split partition of the evaluation corpus, and
// the holdout seal (evaluation-plan.md §3.2–§3.3; corpus-protocol.md).
//
// EVALUATION TOOLING ONLY. Not imported by the Worker, the sync job or the
// lookup path (test/intel/boundaries.test.ts). It performs no network access,
// visits nothing, and makes no passive lookup: it works on corpus records
// already collected under the protocol. In M1 it runs on SYNTHETIC corpora.
//
// SPLITTING WITHOUT LEAKAGE
// -------------------------
// Items are split by GROUP, never by row. Union-find joins two items when they
// share any of:
//   - a registrable domain (PSL, private section included);
//   - an annotator-assigned campaign id;
//   - a near-duplicate key: the same host and path once query, fragment and
//     token-like path segments are removed.
// A group goes to the holdout only if EVERY item in it was reported after the
// cutoff; a group that straddles the cutoff goes wholly to development.

import { registrableDomainOf } from '../../url/psl.ts';

export type Label = 'phishing' | 'legitimate';
export type Split = 'development' | 'holdout';

export interface CorpusItem {
  readonly id: string;
  readonly label: Label;
  /// The link as collected (stored defanged; passed here re-fanged in memory).
  readonly url: string;
  /// t₀: when the item was independently reported (phishing) or collected.
  readonly reportedAt: number;
  readonly campaignId: string | null;
  readonly sector: string;
  readonly language: string;
  /// Path-specific threat on a shared host: reported as its own stratum.
  readonly pathSpecific: boolean;
}

export interface PartitionResult {
  readonly assignment: ReadonlyMap<string, Split>;
  readonly groupOf: ReadonlyMap<string, string>;
  readonly groups: number;
}

const TOKEN_SEGMENT = /^(?=.*\d)[A-Za-z0-9_-]{8,}$|^[A-Za-z0-9_-]{24,}$/;

function hostOf(url: string): string | null {
  try {
    return new URL(url).hostname;
  } catch {
    return null;
  }
}

/// Host + path with query, fragment and token-like segments removed.
export function nearDuplicateKey(url: string): string | null {
  let parsed: URL;
  try {
    parsed = new URL(url);
  } catch {
    return null;
  }
  const segments = parsed.pathname
    .split('/')
    .filter((s) => s.length > 0)
    .map((s) => (TOKEN_SEGMENT.test(s) ? '*' : s.toLowerCase()));
  return `${parsed.hostname}/${segments.join('/')}`;
}

/// Renders a link non-clickable for storage and display (NFR-13).
export function defang(url: string): string {
  return url.replace(/^http/i, 'hxxp').replace(/\./g, '[.]');
}

export function refang(defanged: string): string {
  return defanged.replace(/^hxxp/i, 'http').replace(/\[\.\]/g, '.');
}

class UnionFind {
  private readonly parent = new Map<string, string>();
  find(x: string): string {
    let root = x;
    while (this.parent.has(root) && this.parent.get(root) !== root) root = this.parent.get(root)!;
    let node = x;
    while (node !== root) {
      const next = this.parent.get(node) ?? root;
      this.parent.set(node, root);
      node = next;
    }
    if (!this.parent.has(root)) this.parent.set(root, root);
    return root;
  }
  union(a: string, b: string): void {
    const ra = this.find(a);
    const rb = this.find(b);
    if (ra !== rb) this.parent.set(ra > rb ? ra : rb, ra > rb ? rb : ra);
  }
}

export function partition(items: readonly CorpusItem[], cutoff: number): PartitionResult {
  const uf = new UnionFind();
  for (const item of items) {
    const node = `item:${item.id}`;
    uf.find(node);
    const host = hostOf(item.url);
    const registrable = host === null ? null : registrableDomainOf(host);
    if (registrable !== null) uf.union(node, `rd:${registrable}`);
    else if (host !== null) uf.union(node, `host:${host}`);
    if (item.campaignId !== null) uf.union(node, `campaign:${item.campaignId}`);
    const near = nearDuplicateKey(item.url);
    if (near !== null) uf.union(node, `near:${near}`);
  }

  const groupOf = new Map<string, string>();
  const groupAfterCutoff = new Map<string, boolean>();
  for (const item of items) {
    const group = uf.find(`item:${item.id}`);
    groupOf.set(item.id, group);
    const after = item.reportedAt > cutoff;
    groupAfterCutoff.set(group, (groupAfterCutoff.get(group) ?? true) && after);
  }
  const assignment = new Map<string, Split>();
  for (const item of items) {
    const group = groupOf.get(item.id)!;
    assignment.set(item.id, groupAfterCutoff.get(group) ? 'holdout' : 'development');
  }
  return { assignment, groupOf, groups: groupAfterCutoff.size };
}

export interface HoldoutRequirements {
  readonly minLegitimate: number;
  readonly minPhishing: number;
}

/// evaluation-plan.md §3.2: minimums PER SPLIT — the holdout itself must hold
/// at least 400 legitimate items (owner correction) and, as proposed, 100
/// phishing items.
export const HOLDOUT_REQUIREMENTS: HoldoutRequirements = { minLegitimate: 400, minPhishing: 100 };

export interface SplitReport {
  readonly counts: Record<Split, Record<Label, number>>;
  readonly pathSpecific: Record<Split, number>;
  readonly missingStrata: readonly string[];
  readonly meetsRequirements: boolean;
}

export function reportSplit(
  items: readonly CorpusItem[],
  result: PartitionResult,
  requirements: HoldoutRequirements = HOLDOUT_REQUIREMENTS,
): SplitReport {
  const counts: SplitReport['counts'] = {
    development: { phishing: 0, legitimate: 0 },
    holdout: { phishing: 0, legitimate: 0 },
  };
  const pathSpecific: Record<Split, number> = { development: 0, holdout: 0 };
  const strata = new Map<string, Set<Split>>();
  for (const item of items) {
    const split = result.assignment.get(item.id)!;
    counts[split][item.label] += 1;
    if (item.pathSpecific) pathSpecific[split] += 1;
    for (const key of [`sector:${item.sector}`, `language:${item.language}`]) {
      if (!strata.has(key)) strata.set(key, new Set());
      strata.get(key)!.add(split);
    }
  }
  const missingStrata = [...strata.entries()]
    .filter(([, splits]) => splits.size < 2)
    .map(([key, splits]) => `${key} only in ${[...splits].join(',')}`)
    .sort();
  const meets = (split: Split) =>
    counts[split].legitimate >= requirements.minLegitimate &&
    counts[split].phishing >= requirements.minPhishing;
  return {
    counts,
    pathSpecific,
    missingStrata,
    meetsRequirements: meets('development') && meets('holdout'),
  };
}

export interface HoldoutManifest {
  readonly manifestVersion: 1;
  readonly cutoff: string;
  readonly items: readonly { readonly id: string; readonly label: Label; readonly group: string }[];
}

/// The holdout manifest in canonical form: holdout items only, sorted by id.
export function holdoutManifest(
  items: readonly CorpusItem[],
  result: PartitionResult,
  cutoff: number,
): HoldoutManifest {
  return {
    manifestVersion: 1,
    cutoff: new Date(cutoff).toISOString(),
    items: items
      .filter((item) => result.assignment.get(item.id) === 'holdout')
      .map((item) => ({ id: item.id, label: item.label, group: result.groupOf.get(item.id)! }))
      .sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0)),
  };
}

/// SHA-256 of the canonical manifest JSON. Recorded in the repository BEFORE
/// any source is evaluated against the holdout; approved at G7.
export async function sealManifest(manifest: HoldoutManifest): Promise<string> {
  const bytes = new TextEncoder().encode(JSON.stringify(manifest));
  const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', bytes));
  return [...digest].map((b) => b.toString(16).padStart(2, '0')).join('');
}

/// Recorded when the acceptance thresholds are frozen and G7 is approved.
export interface FrozenThresholds {
  /// The seal of the holdout these thresholds will be judged against.
  readonly holdoutSealSha256: string;
  /// SHA-256 of the frozen threshold document.
  readonly thresholdsSha256: string;
  readonly frozenOn: string;
  /// The owner's G7 approval date; null until given.
  readonly g7ApprovedOn: string | null;
}

export type HoldoutAccess =
  | { readonly allowed: true }
  | { readonly allowed: false; readonly reason: 'thresholds_not_frozen' | 'g7_not_approved' | 'seal_mismatch' };

/// The sealed holdout may not be inspected before the acceptance thresholds
/// are frozen and G7 is approved (owner instruction, 2026-11-25). Every tool
/// that reads holdout items must call this first and stop unless allowed.
export function holdoutAccess(sealSha256: string, frozen: FrozenThresholds | null): HoldoutAccess {
  if (frozen === null) return { allowed: false, reason: 'thresholds_not_frozen' };
  if (frozen.holdoutSealSha256 !== sealSha256) return { allowed: false, reason: 'seal_mismatch' };
  if (frozen.g7ApprovedOn === null) return { allowed: false, reason: 'g7_not_approved' };
  return { allowed: true };
}
