// Local administrative alerts (plan §5.3; owner decision 2026-11-25; S29).
//
// SOURCE-SIDE INFORMATION ONLY. Every field below describes the feed, a
// generation or a hold — values the SOURCE published. No variant has a field
// that could carry a user-submitted hostname, and the lookup path cannot
// import this module (test/intel/boundaries.test.ts).

export type AdminAlert =
  | {
      readonly kind: 'hold_created';
      readonly sourceId: string;
      readonly generation: number;
      readonly holdId: number;
      readonly listedValue: string;
      readonly sourceCategory: string | null;
      readonly heldAt: number;
    }
  | {
      readonly kind: 'hold_review_overdue';
      readonly sourceId: string;
      readonly holdId: number;
      readonly listedValue: string;
      readonly heldAt: number;
      readonly ageMs: number;
    }
  | {
      readonly kind: 'mass_change_withheld';
      readonly sourceId: string;
      readonly generation: number;
      readonly reason: 'mass_delisting_unconfirmed' | 'mass_addition_unconfirmed';
      readonly withheldAdditions: number;
      /// Removals the feed asked for that were WITHHELD (a suspected mass delisting).
      readonly withheldRemovals: number;
      /// Removals that WERE applied (a mass addition still honours its removals).
      readonly removals: number;
    }
  | {
      /// A suspected mass delisting OR mass addition changed state (plan §4.7.2,
      /// §4.7.3). Counts only. (The kind's name predates the addition rule.)
      readonly kind: 'delisting_suspicion';
      readonly sourceId: string;
      readonly suspicionId: number;
      readonly direction: 'removal' | 'addition';
      /// A single large feed, or the rolling-window total (plan §4.7.3).
      readonly trigger: 'single_feed' | 'cumulative';
      readonly event:
        | 'opened'
        | 'superseded'
        | 'refuted'
        | 'awaiting_corroboration'
        | 'contradicted'
        | 'requires_operator'
        | 'confirmed';
      readonly suspected: number;
      readonly persisting: number;
      readonly countedObservations: number;
      /// The corroboration reason code, when one applies.
      readonly detail: string | null;
      /// Set when the change was confirmed by an operator's recorded acceptance.
      readonly acceptedByOperator: boolean;
    }
  | {
      readonly kind: 'sync_failed';
      readonly sourceId: string;
      readonly code: string;
    };

export interface AlertSink {
  emit(alert: AdminAlert): void;
}

/// Writes one structured line per alert to the operator's local log.
export const localAlertSink: AlertSink = {
  emit(alert) {
    console.warn(JSON.stringify({ intelAlert: alert }));
  },
};

/// Collects alerts in memory (tests, and local operator tooling).
export class MemoryAlertSink implements AlertSink {
  readonly alerts: AdminAlert[] = [];
  emit(alert: AdminAlert): void {
    this.alerts.push(alert);
  }
}
