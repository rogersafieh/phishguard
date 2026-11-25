// T539: the machine-readable mirror of licence-register.md, and its gate.
//
// Constitution v2.3.0, "Threat-intelligence sources", item 1 and 4: a source
// may be downloaded — even for evaluation — or used for lookups only with a
// licence entry, the approval for THAT use, and a review date not yet passed.
// An overdue review makes the source unavailable.
//
// Every value here must match specs/005-threat-intelligence/licence-register.md;
// test/intel/licence_register.test.ts pins the CERT Polska entry to the gate
// statuses recorded there. Changing a status here without the owner's recorded
// approval is a governance breach, not a code change.

export type G4Status = 'none' | 'in_principle' | 'final';
export type G6Status = 'none' | 'conditional' | 'effective';

export interface LicenceEntry {
  readonly sourceId: string;
  readonly termsUrl: string;
  readonly verifiedOn: string;
  readonly g4: G4Status;
  readonly g6Evaluation: G6Status;
  /// Per-source production approval (G8/G9). Never true in Feature 005 yet.
  readonly productionApproved: boolean;
  /// ISO date; null until set at final G4.
  readonly reviewDueOn: string | null;
  /// Synthetic fixtures used by tests. Never a real source.
  readonly synthetic: boolean;
}

export type SourceUse = 'evaluation_sync' | 'production_lookup' | 'synthetic_test';

export type LicenceDecision =
  | { readonly allowed: true }
  | {
      readonly allowed: false;
      readonly reason:
        | 'unregistered'
        | 'licence_not_final'
        | 'evaluation_not_effective'
        | 'production_not_approved'
        | 'review_date_unset'
        | 'review_overdue'
        | 'synthetic_only'
        | 'not_synthetic';
    };

export const LICENCE_REGISTER: readonly LicenceEntry[] = Object.freeze([
  Object.freeze({
    sourceId: 'cert-pl-warning-list',
    termsUrl: 'https://cert.pl/en/warning-list/',
    // Re-verified 2026-11-25 (English and Polish pages); no change found.
    verifiedOn: '2026-11-25',
    // Final approval, with its evaluationUseLimits, given by the owner on
    // 2026-11-25 (tasks.md, round 7). Evaluation only: production is G8/G9.
    g4: 'final',
    // Effective 2026-11-25: G1, G2a, G3a and final G4 are all recorded
    // (the owner-decided G6 condition, round 6).
    g6Evaluation: 'effective',
    productionApproved: false,
    // 2026-11-25 + 90 days, as the owner stated.
    reviewDueOn: '2027-02-23',
    synthetic: false,
  }),
]);

export function licenceEntryFor(
  sourceId: string,
  register: readonly LicenceEntry[] = LICENCE_REGISTER,
): LicenceEntry | undefined {
  return register.find((entry) => entry.sourceId === sourceId);
}

const DAY_MS = 24 * 60 * 60 * 1000;

export function licenceDecision(
  entry: LicenceEntry | undefined,
  use: SourceUse,
  nowMs: number,
): LicenceDecision {
  if (entry === undefined) return { allowed: false, reason: 'unregistered' };

  if (use === 'synthetic_test') {
    return entry.synthetic ? { allowed: true } : { allowed: false, reason: 'not_synthetic' };
  }
  if (entry.synthetic) return { allowed: false, reason: 'synthetic_only' };

  if (entry.g4 !== 'final') return { allowed: false, reason: 'licence_not_final' };
  if (use === 'evaluation_sync' && entry.g6Evaluation !== 'effective') {
    return { allowed: false, reason: 'evaluation_not_effective' };
  }
  if (use === 'production_lookup' && !entry.productionApproved) {
    return { allowed: false, reason: 'production_not_approved' };
  }
  if (entry.reviewDueOn === null) return { allowed: false, reason: 'review_date_unset' };
  const due = Date.parse(`${entry.reviewDueOn}T00:00:00Z`);
  if (!Number.isFinite(due) || nowMs >= due + DAY_MS) {
    return { allowed: false, reason: 'review_overdue' };
  }
  return { allowed: true };
}
