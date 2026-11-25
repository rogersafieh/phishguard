// T533–T535: one synchronisation run for one source (plan §4.2).
//
//   licence gate ─refuse─▶ exit                          (nothing fetched)
//   acquire lease ─fail─▶ skipped_concurrent             (nothing written)
//   recover residues (I6)
//   fetch ─fail─▶ record error; exit                    (active untouched)
//   content rejected before ─▶ exit
//   content == active ─▶ heartbeat (never a confirmation: identical content proves nothing)
//   parse + structural gates ─fail─▶ exit                (active untouched)
//   a suspected mass delisting or mass addition is open ─▶ observe it (plan
//       §4.7.2, §4.7.3): nothing is applied unless the suspected entries
//       persisted over K counted observations AND the JSON corroborates them
//       (or an operator accepted it)
//   diff vs active → gates → allocate G → stage (fenced, chunked) → validate
//   activate (one CAS transaction) → bookkeeping → alerts
//
// A failed or interrupted run can never alter what readers see: staged rows are
// invisible (I2), the only reader-visible write is the activation CAS (I3), a
// job without the lease writes nothing (I5), and residues are reverted before
// anything new is allocated (I6, I4).
//
// THE FEED IS INJECTED. This module performs no network access of its own. In
// M2-L only synthetic fixtures are passed in; the licence gate refuses every
// real source until its G6 authorisation is effective.

import { MemoryAlertSink, type AdminAlert, type AlertSink } from '../alerts.ts';
import { contentSha256, keyringEntry, type Keyring } from '../crypto/keyring.ts';
import { licenceDecision, type LicenceEntry, type SourceUse } from '../register/licence_register.ts';
import { highImpactTrigger, type WatchlistEntry, WATCHLIST } from '../review/high_impact.ts';
import { parseDomainList } from '../sources/domain_list.ts';
import type { SourceDescriptor } from '../sources/types.ts';
import type { SqlDatabase } from '../store/db.ts';
import { FENCE } from '../store/schema.ts';
import type { GenerationKind, IncompleteReason, MatchType } from '../types.ts';
import { computeDiff, type LiveHold, type VisibleIndicator } from './diff.ts';
import { evaluateAdditionCorroboration } from './addition.ts';
import {
  assessAdditionObservation,
  assessObservation,
  evaluateCorroboration,
  type CorroborationReason,
  type CorroborationSnapshot,
  type CorroborationStatus,
  type ObservationReason,
} from './delisting.ts';
import { decideGeneration, parseErrorTooHigh } from './gates.ts';
import {
  activateGeneration,
  allocateGeneration,
  heartbeat,
  markFailed,
  readControl,
  recordAttempt,
  validateStaged,
  windowUsage,
} from './generation.ts';
import { acquireLease, LeaseLostError, newLeaseToken, releaseLease, renewLease } from './lease.ts';
import { recover, revertGeneration } from './revert.ts';
import { stageChanges } from './stage.ts';
import {
  closeSuspicion,
  countObservation,
  createSuspicion,
  governingSuspicion,
  recordCorroboration,
  recordObservation,
  seenContent,
  suspectedValues,
  type Suspicion,
  type SuspicionDirection,
} from './suspicion.ts';

export interface FetchedFeed {
  readonly status: number;
  readonly bytes: Uint8Array;
  /// The Content-Length the server declared, if any.
  readonly declaredLength: number | null;
}

export interface SyncDeps {
  readonly db: SqlDatabase;
  readonly descriptor: SourceDescriptor;
  readonly licence: LicenceEntry | undefined;
  readonly use: SourceUse;
  readonly fetchFeed: () => Promise<FetchedFeed>;
  readonly keyring: Keyring;
  readonly now: () => number;
  readonly leaseTtlMs: number;
  readonly alerts?: AlertSink;
  readonly watchlist?: readonly WatchlistEntry[];
  readonly newToken?: () => string;
  /// The source's own listing time per entry, when it publishes one separately
  /// (listing_times.ts). Absent entries are stored with a NULL listing time.
  readonly listedAt?: ReadonlyMap<string, number>;
  /// The source's own JSON listing, fetched ONLY when a suspected mass
  /// delisting is ready for corroboration (plan §4.7.2), so the download
  /// cadence is not spent otherwise. Absent, null or throwing: not available.
  readonly corroboration?: () => Promise<CorroborationSnapshot | null>;
}

export type SyncFailure =
  | 'http_status'
  | 'length_mismatch'
  | 'too_large'
  | 'not_utf8'
  | 'line_too_long'
  | 'too_many_entries'
  | 'parse_error_rate'
  | 'below_entry_floor'
  | 'published_at_in_future'
  | 'replay'
  | 'staging_mismatch';

export type SyncOutcome =
  | { readonly kind: 'refused'; readonly reason: string }
  | { readonly kind: 'skipped_concurrent' }
  | { readonly kind: 'fetch_failed' }
  | { readonly kind: 'rejected_content' }
  | { readonly kind: 'heartbeat' }
  | {
      /// A suspected mass delisting OR mass addition is open and this feed
      /// changed nothing visible: the last trusted generation stays active.
      /// (The kind's name predates the addition rule.)
      readonly kind: 'delisting_observed';
      readonly suspicionId: number;
      readonly direction: SuspicionDirection;
      readonly reason: ObservationReason;
      readonly counted: boolean;
      readonly countedObservations: number;
      /// Null when the feed was not parsed (an identical repeat).
      readonly persistenceRatio: number | null;
      readonly corroboration: CorroborationSummary | null;
      readonly requiresOperator: boolean;
    }
  | { readonly kind: 'failed'; readonly code: SyncFailure }
  | { readonly kind: 'lease_lost' }
  | {
      readonly kind: 'activated';
      readonly generation: number;
      readonly generationKind: GenerationKind;
      readonly incompleteReason: IncompleteReason | null;
      readonly added: number;
      readonly removed: number;
      readonly held: number;
      readonly materialised: number;
      readonly withdrawn: number;
      /// Additions, holds and materialisations NOT applied (a mass change).
      readonly withheld: number;
      /// Removals the feed asked for that were NOT applied (a suspected mass delisting).
      readonly withheldRemovals: number;
    };

/// How far ahead of our clock a source's own `published-at` may be. Beyond
/// it the fetch fails: a far-future timestamp would otherwise make every later
/// genuine feed look like a replay (S3) and freeze the source.
export const MAX_PUBLISHED_AT_SKEW_MS = 60 * 60 * 1000;

/// What the JSON check reported, for either direction. Counts only.
export interface CorroborationSummary {
  readonly status: CorroborationStatus;
  readonly reason: CorroborationReason;
  readonly counts: Readonly<Record<string, number>>;
}

type SuspicionEvent = Extract<AdminAlert, { kind: 'delisting_suspicion' }>['event'];

function observed(
  suspicion: Suspicion,
  reason: ObservationReason,
  counted: boolean,
  countedObservations: number,
  persistenceRatio: number | null,
  corroboration: CorroborationSummary | null,
  requiresOperator: boolean,
): SyncOutcome {
  return {
    kind: 'delisting_observed',
    suspicionId: suspicion.id,
    direction: suspicion.direction,
    reason,
    counted,
    countedObservations,
    persistenceRatio,
    corroboration,
    requiresOperator,
  };
}

export async function runSync(deps: SyncDeps): Promise<SyncOutcome> {
  const { db, descriptor } = deps;
  const alerts = deps.alerts ?? new MemoryAlertSink();

  const licence = licenceDecision(deps.licence, deps.use, deps.now());
  if (!licence.allowed) return { kind: 'refused', reason: licence.reason };
  const gates = descriptor.gates;
  if (gates === null) return { kind: 'refused', reason: 'gates_not_configured' };
  if (deps.use !== 'synthetic_test' && descriptor.fetchUrl === null) {
    return { kind: 'refused', reason: 'fetch_url_unconfirmed' };
  }

  const lease = await acquireLease(db, (deps.newToken ?? newLeaseToken)(), deps.now(), deps.leaseTtlMs);
  if (lease === null) return { kind: 'skipped_concurrent' };

  const fail = async (code: SyncFailure): Promise<SyncOutcome> => {
    await recordAttempt(db, lease, code, deps.now());
    alerts.emit({ kind: 'sync_failed', sourceId: descriptor.id, code });
    return { kind: 'failed', code };
  };

  try {
    await recover(db, lease, deps.now());

    let fetched: FetchedFeed;
    try {
      fetched = await deps.fetchFeed();
    } catch {
      await recordAttempt(db, lease, 'fetch_error', deps.now());
      alerts.emit({ kind: 'sync_failed', sourceId: descriptor.id, code: 'fetch_error' });
      return { kind: 'fetch_failed' };
    }
    const fetchedAt = deps.now();
    if (fetched.status !== 200) return await fail('http_status');
    if (fetched.declaredLength !== null && fetched.declaredLength !== fetched.bytes.byteLength) {
      return await fail('length_mismatch');
    }
    if (fetched.bytes.byteLength > descriptor.limits.maxBytes) return await fail('too_large');

    const sha = await contentSha256(fetched.bytes);
    const control = await readControl(db);
    const key = keyringEntry(deps.keyring, control.keyVersion);
    if (key === undefined) return { kind: 'refused', reason: 'key_unavailable' };

    const wasRejected = await db
      .prepare('SELECT 1 AS hit FROM rejected_content WHERE content_sha256 = ?')
      .bind(sha)
      .first<{ hit: number }>();
    if (wasRejected !== null) {
      await recordAttempt(db, lease, 'rejected_content', deps.now());
      return { kind: 'rejected_content' };
    }

    const active = control.active;
    let suspicion = await governingSuspicion(db, lease, control.activeGen, deps.now());
    if (suspicion !== null && (await seenContent(db, suspicion.id)).has(sha)) {
      // A frozen repeat proves nothing about completeness (owner, round 9).
      await heartbeat(db, lease, deps.now());
      await recordObservation(db, lease, suspicion.id, fetchedAt, sha, 'identical_content', -1, -1, null);
      return observed(suspicion, 'identical_content', false, suspicion.countedObservations, null, null, false);
    }
    // Unchanged content is a heartbeat, EXCEPT for a withheld change whose
    // suspicion record is missing (for example a crash between activation and
    // bookkeeping): that is judged again below, which re-opens it. Identical
    // content never confirms anything (plan §4.7.2, §4.7.3).
    if (
      suspicion === null &&
      active !== null &&
      sha === active.contentSha256 &&
      active.incompleteReason !== 'mass_delisting_unconfirmed' &&
      active.incompleteReason !== 'mass_addition_unconfirmed'
    ) {
      await heartbeat(db, lease, deps.now());
      return { kind: 'heartbeat' };
    }

    const parsed = parseDomainList(fetched.bytes, {
      matchType: descriptor.matchType,
      defaultCategory: descriptor.defaultCategory,
      maxLineLength: descriptor.limits.maxLineLength,
      maxEntries: descriptor.limits.maxEntries,
      ...(deps.listedAt === undefined ? {} : { listedAt: deps.listedAt }),
    });
    if (!parsed.ok) return await fail(parsed.code);
    if (parseErrorTooHigh(parsed.entryLines, parsed.rejected, gates)) return await fail('parse_error_rate');
    if (parsed.entries.length < gates.minEntries) return await fail('below_entry_floor');
    if (parsed.sourcePublishedAt !== null && parsed.sourcePublishedAt > fetchedAt + MAX_PUBLISHED_AT_SKEW_MS) {
      return await fail('published_at_in_future');
    }
    if (
      parsed.sourcePublishedAt !== null &&
      active?.sourcePublishedAt != null &&
      parsed.sourcePublishedAt < active.sourcePublishedAt
    ) {
      await db
        .prepare(
          `INSERT OR IGNORE INTO rejected_content (content_sha256, gen_id, reason, at)
           SELECT ?, NULL, 'replay', ? WHERE ${FENCE}`,
        )
        .bind(sha, deps.now(), lease.token, lease.fence)
        .run();
      return await fail('replay');
    }

    const parent = control.activeGen;
    const visible = parent === null ? [] : await visibleIndicators(db, parent);
    const holds = parent === null ? [] : await liveHolds(db, parent);
    const watchlist = deps.watchlist ?? WATCHLIST;
    const diff = computeDiff(parsed.entries, visible, holds, (value) => highImpactTrigger(value, watchlist));
    // What the rolling window has already applied (plan §4.7.3).
    const window =
      parent === null ? null : await windowUsage(db, parent, visible.length, fetchedAt, gates.cumulative.windowMs);

    // An open ADDITION suspicion yields to a mass removal: the feed is then
    // judged afresh below, which withholds it and opens a delisting suspicion.
    if (
      suspicion !== null &&
      suspicion.direction === 'addition' &&
      decideGeneration(diff, visible.length, gates, window).kind === 'withheld'
    ) {
      await closeSuspicion(db, lease, suspicion.id, 'superseded', 'mass_removal_observed', null, deps.now());
      alerts.emit({
        kind: 'delisting_suspicion',
        sourceId: descriptor.id,
        suspicionId: suspicion.id,
        direction: suspicion.direction,
        trigger: suspicion.trigger,
        event: 'superseded',
        suspected: suspicion.suspectedCount,
        persisting: 0,
        countedObservations: suspicion.countedObservations,
        detail: 'mass_removal_observed',
        acceptedByOperator: suspicion.acceptedAt !== null,
      });
      suspicion = null;
    }

    // ── An open suspected mass change (plan §4.7.2 removals, §4.7.3 additions) ──
    let confirmedChange: {
      suspicion: Suspicion;
      suspected: ReadonlySet<string>;
      byOperator: boolean;
    } | null = null;
    if (suspicion !== null) {
      const sus = suspicion;
      const adding = sus.direction === 'addition';
      const policy = gates.delisting;
      const suspected = await suspectedValues(db, sus.id);
      const suspectedSet = new Set(suspected);
      const feedSet = new Set(parsed.entries.map((e) => e.value));
      // Entries of this feed's diff, in the direction under suspicion, that are
      // NOT in the suspected set: a further mass of them is a different fault.
      const otherChanges = adding
        ? diff.additions.filter((e) => !suspectedSet.has(e.value)).length +
          diff.newHolds.filter((h) => !suspectedSet.has(h.entry.value)).length
        : diff.removals.filter((r) => !suspectedSet.has(r.value)).length;
      const assessment = (adding ? assessAdditionObservation : assessObservation)({
        suspected,
        feed: feedSet,
        otherRemovals: otherChanges,
        trustedEntryCount: visible.length,
        fetchedAt,
        publishedAt: parsed.sourcePublishedAt,
        contentSha256: sha,
        // Identical repeats were already turned away before parsing.
        seenShas: new Set(),
        lastCountedAt: sus.lastCountedAt,
        lastCountedPublishedAt: sus.lastCountedPublishedAt,
        maxRemovalRatio: adding ? gates.maxAdditionRatio : gates.maxRemovalRatio,
        config: policy,
      });
      const note = (reason: string, corroboration: string | null) =>
        recordObservation(db, lease, sus.id, fetchedAt, sha, reason, assessment.persisting, assessment.reappeared, corroboration);
      const alert = (event: SuspicionEvent, count: number, detail: string | null) =>
        alerts.emit({
          kind: 'delisting_suspicion',
          sourceId: descriptor.id,
          suspicionId: sus.id,
          direction: sus.direction,
          trigger: sus.trigger,
          event,
          suspected: sus.suspectedCount,
          persisting: assessment.persisting,
          countedObservations: count,
          detail,
          acceptedByOperator: sus.acceptedAt !== null,
        });

      if (assessment.reason === 'refuted') {
        // The suspected change did not hold: a removal came back, or an addition
        // vanished, so the opening feed was cut off or injected. This feed is
        // then judged afresh against the trusted list, below.
        await note('refuted', null);
        await closeSuspicion(
          db,
          lease,
          sus.id,
          'refuted',
          adding ? 'additions_vanished' : 'removals_reappeared',
          null,
          deps.now(),
        );
        alert('refuted', sus.countedObservations, null);
      } else if (assessment.reason !== 'counted') {
        await note(assessment.reason, null);
        await heartbeat(db, lease, deps.now());
        return observed(sus, assessment.reason, false, sus.countedObservations, assessment.persistenceRatio, null, false);
      } else {
        const count = await countObservation(db, lease, sus.id, fetchedAt, parsed.sourcePublishedAt);
        await heartbeat(db, lease, deps.now());
        if (count < policy.observationsRequired) {
          await note('counted', null);
          return observed(sus, 'counted', true, count, assessment.persistenceRatio, null, false);
        }
        const byOperator = sus.acceptedAt !== null;
        if (!byOperator) {
          // The ceiling counts what the window had ALREADY applied as well, so
          // several smaller steps cannot add up to an automatic confirmation.
          const share = (sus.suspectedCount + sus.priorChanged) / Math.max(1, sus.windowBaseline);
          const ceiling = adding ? policy.maxAutoConfirmAdditionRatio : policy.maxAutoConfirmRemovalRatio;
          if (share > ceiling) {
            await note('counted', 'requires_operator');
            await recordCorroboration(db, lease, sus.id, 'requires_operator', null, null);
            alert('requires_operator', count, 'above_automatic_ceiling');
            return observed(sus, 'counted', true, count, assessment.persistenceRatio, null, true);
          }
          let json: CorroborationSnapshot | null = null;
          try {
            json = deps.corroboration === undefined ? null : await deps.corroboration();
          } catch {
            json = null;
          }
          const evidence = {
            json,
            suspected: assessment.persistingValues,
            stable: visible.map((v) => v.value).filter((v) => !suspectedSet.has(v) && feedSet.has(v)),
            openedAt: sus.openedAt,
            trustedFetchedAt: sus.trustedFetchedAt,
            observedAt: fetchedAt,
            previousJsonSha: sus.lastJsonSha256,
            previousJsonPublishedAt: sus.lastJsonPublishedAt,
            thresholds: policy.corroboration,
          };
          const checked = adding ? evaluateAdditionCorroboration(evidence) : evaluateCorroboration(evidence);
          const result: CorroborationSummary = {
            status: checked.status,
            reason: checked.reason,
            counts: { ...checked.counts },
          };
          const summary = `${result.status}:${result.reason}`;
          await note('counted', summary);
          await recordCorroboration(db, lease, sus.id, summary, json?.contentSha256 ?? null, json?.publishedAt ?? null);
          if (result.status !== 'corroborated') {
            alert(result.status === 'contradicted' ? 'contradicted' : 'awaiting_corroboration', count, result.reason);
            return observed(sus, 'counted', true, count, assessment.persistenceRatio, result, false);
          }
        } else {
          await note('counted', 'operator_accepted');
        }
        confirmedChange = { suspicion: sus, suspected: suspectedSet, byOperator };
      }
    }

    // A confirmed change is judged by the ordinary gates on everything ELSE in
    // the feed, so the change just confirmed cannot re-trigger a gate, while
    // anything else this feed brings still faces them.
    const confirmedSet = confirmedChange?.suspected ?? null;
    const gateDiff =
      confirmedSet === null || confirmedChange === null
        ? diff
        : confirmedChange.suspicion.direction === 'addition'
          ? {
              ...diff,
              additions: diff.additions.filter((e) => !confirmedSet.has(e.value)),
              newHolds: diff.newHolds.filter((h) => !confirmedSet.has(h.entry.value)),
            }
          : { ...diff, removals: diff.removals.filter((r) => !confirmedSet.has(r.value)) };
    const decision = decideGeneration(gateDiff, visible.length, gates, window);

    // A suspected mass delisting applies NOTHING: the last trusted list stays in
    // force. A mass addition withholds the additions and still honours its
    // (below-R) removals. (Changed 2026-11-25.)
    const plan =
      decision.kind === 'full'
        ? diff
        : decision.kind === 'withheld'
          ? { additions: [], newHolds: [], materialisations: [], removals: [], withdrawals: [] }
          : { additions: [], newHolds: [], materialisations: [], removals: diff.removals, withdrawals: diff.withdrawals };
    const withheld =
      decision.kind === 'full'
        ? 0
        : diff.additions.length + diff.newHolds.length + diff.materialisations.length;
    const withheldRemovals = decision.kind === 'withheld' ? diff.removals.length : 0;
    // F3 still holds without carrying the reason forward: the retained list is
    // the baseline, so a later, different feed that shrinks it by more than R is
    // withheld again, and one that does not is an ordinary change.
    const incompleteReason: IncompleteReason | null = decision.kind === 'full' ? null : decision.reason;

    const alloc = await allocateGeneration(
      db,
      lease,
      {
        kind: decision.kind,
        completeness: incompleteReason === null ? 'complete' : 'incomplete',
        incompleteReason,
        keyVersion: key.version,
        contentSha256: sha,
        sourcePublishedAt: parsed.sourcePublishedAt,
        fetchedAt,
        entryCount:
          visible.length - plan.removals.length + plan.additions.length + plan.materialisations.length,
        addedCount: plan.additions.length + plan.materialisations.length,
        removedCount: plan.removals.length,
        heldCount: plan.newHolds.length,
      },
      deps.now(),
    );
    if (alloc === null) return { kind: 'lease_lost' };

    await stageChanges(
      {
        db,
        lease,
        genId: alloc.genId,
        parentGen: alloc.parentGen,
        key,
        nowMs: deps.now(),
        chunkRows: descriptor.limits.chunkRows,
        renew: () => renewLease(db, lease, deps.now(), deps.leaseTtlMs),
      },
      plan,
    );

    const valid = await validateStaged(db, lease, alloc.genId, {
      added: plan.additions.length + plan.materialisations.length,
      removed: plan.removals.length,
      held: plan.newHolds.length,
      materialised: plan.materialisations.length,
      withdrawn: plan.withdrawals.length,
    });
    if (!valid) {
      await markFailed(db, lease, alloc.genId, deps.now());
      await revertGeneration(db, lease, alloc.genId, deps.now());
      return await fail('staging_mismatch');
    }

    const activated = await activateGeneration(
      db,
      lease,
      alloc,
      { confirmsContent: true, keyVersion: key.version, fetchedAt },
      deps.now(),
    );
    if (!activated) return { kind: 'lease_lost' };

    if (confirmedChange !== null) {
      const done = confirmedChange;
      const adding = done.suspicion.direction === 'addition';
      await closeSuspicion(
        db,
        lease,
        done.suspicion.id,
        'confirmed',
        done.byOperator ? 'operator_accepted' : 'persisted_and_corroborated',
        alloc.genId,
        deps.now(),
      );
      alerts.emit({
        kind: 'delisting_suspicion',
        sourceId: descriptor.id,
        suspicionId: done.suspicion.id,
        direction: done.suspicion.direction,
        trigger: done.suspicion.trigger,
        event: 'confirmed',
        suspected: done.suspicion.suspectedCount,
        persisting: adding
          ? diff.additions.filter((e) => done.suspected.has(e.value)).length +
            diff.newHolds.filter((h) => done.suspected.has(h.entry.value)).length
          : diff.removals.filter((r) => done.suspected.has(r.value)).length,
        countedObservations: done.suspicion.countedObservations + 1,
        detail: null,
        acceptedByOperator: done.byOperator,
      });
    }
    if (decision.kind !== 'full' && parent !== null) {
      const adding = decision.kind === 'removals_only';
      // The trusted list's own fetch time: the last generation that was not
      // itself a withheld one (a re-key keeps its parent's content).
      const trusted = await db
        .prepare(
          `SELECT gen_id, fetched_at FROM generations
            WHERE gen_id <= ? AND kind IN ('full','removals_only') AND status IN ('active','superseded')
            ORDER BY gen_id DESC LIMIT 1`,
        )
        .bind(parent)
        .first<{ gen_id: number; fetched_at: number }>();
      const suspectedNow = adding
        ? [...diff.additions.map((e) => e.value), ...diff.newHolds.map((h) => h.entry.value)]
        : diff.removals.map((r) => r.value);
      const id =
        suspectedNow.length === 0
          ? null
          : await createSuspicion(
              db,
              lease,
              {
                openedGen: alloc.genId,
                trustedGen: trusted?.gen_id ?? parent,
                openedAt: fetchedAt,
                openedPublishedAt: parsed.sourcePublishedAt,
                openedSha256: sha,
                trustedFetchedAt: trusted?.fetched_at ?? fetchedAt,
                trustedEntryCount: visible.length,
                suspected: suspectedNow,
                direction: adding ? 'addition' : 'removal',
                trigger: decision.trigger,
                priorChanged: adding ? (window?.added ?? 0) : (window?.removed ?? 0),
                windowBaseline: window?.baseline ?? visible.length,
              },
              descriptor.limits.chunkRows,
              () => renewLease(db, lease, deps.now(), deps.leaseTtlMs),
            );
      if (id !== null) {
        alerts.emit({
          kind: 'delisting_suspicion',
          sourceId: descriptor.id,
          suspicionId: id,
          direction: adding ? 'addition' : 'removal',
          trigger: decision.trigger,
          event: 'opened',
          suspected: suspectedNow.length,
          persisting: suspectedNow.length,
          countedObservations: 0,
          detail: decision.trigger,
          acceptedByOperator: false,
        });
      }
    }

    await emitActivationAlerts(
      db,
      alerts,
      descriptor.id,
      alloc.genId,
      decision.kind === 'full' ? null : decision.reason,
      withheld,
      withheldRemovals,
      plan.removals.length,
    );

    return {
      kind: 'activated',
      generation: alloc.genId,
      generationKind: decision.kind,
      incompleteReason,
      added: plan.additions.length,
      removed: plan.removals.length,
      held: plan.newHolds.length,
      materialised: plan.materialisations.length,
      withdrawn: plan.withdrawals.length,
      withheld,
      withheldRemovals,
    };
  } catch (error) {
    if (error instanceof LeaseLostError) return { kind: 'lease_lost' };
    throw error;
  } finally {
    try {
      await releaseLease(db, lease);
    } catch {
      // A crashed job cannot release; its lease simply expires.
    }
  }
}

async function visibleIndicators(db: SqlDatabase, gen: number): Promise<VisibleIndicator[]> {
  const rows = await db
    .prepare(
      `SELECT match_type, display_value, source_category FROM indicators
        WHERE added_gen <= ? AND (removed_gen IS NULL OR removed_gen > ?)`,
    )
    .bind(gen, gen)
    .all<{ match_type: MatchType; display_value: string; source_category: string | null }>();
  return rows.results.map((r) => ({ matchType: r.match_type, value: r.display_value, category: r.source_category }));
}

/// Holds still open at `gen`: neither withdrawn by the source nor materialised.
async function liveHolds(db: SqlDatabase, gen: number): Promise<LiveHold[]> {
  const rows = await db
    .prepare(
      `SELECT hold_id, match_type, display_value, decision FROM held_listings
        WHERE held_gen <= ? AND withdrawn_gen IS NULL AND materialised_gen IS NULL`,
    )
    .bind(gen)
    .all<{ hold_id: number; match_type: MatchType; display_value: string; decision: LiveHold['decision'] }>();
  return rows.results.map((r) => ({
    holdId: r.hold_id,
    matchType: r.match_type,
    value: r.display_value,
    decision: r.decision,
  }));
}

async function emitActivationAlerts(
  db: SqlDatabase,
  alerts: AlertSink,
  sourceId: string,
  genId: number,
  incompleteReason: IncompleteReason | null,
  withheld: number,
  withheldRemovals: number,
  removals: number,
): Promise<void> {
  const created = await db
    .prepare(
      'SELECT hold_id, display_value, source_category, held_at FROM held_listings WHERE held_gen = ?',
    )
    .bind(genId)
    .all<{ hold_id: number; display_value: string; source_category: string | null; held_at: number }>();
  for (const hold of created.results) {
    alerts.emit({
      kind: 'hold_created',
      sourceId,
      generation: genId,
      holdId: hold.hold_id,
      listedValue: hold.display_value,
      sourceCategory: hold.source_category,
      heldAt: hold.held_at,
    });
  }
  if (incompleteReason === 'mass_addition_unconfirmed' || incompleteReason === 'mass_delisting_unconfirmed') {
    alerts.emit({
      kind: 'mass_change_withheld',
      sourceId,
      generation: genId,
      reason: incompleteReason,
      withheldAdditions: withheld,
      withheldRemovals,
      removals,
    });
  }
}
