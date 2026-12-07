// Feature 008, T815: moderation statuses, decisions and the three tiers
// (FR-28-10, -11; research R6).
//
// A tier is derived ONLY from recorded decisions. No count of reports,
// reporters or duplicates is an input to any transition here, so no count can
// raise a tier (constitution, FR-28 clause 6).

import 'package:phishguard/domain/community/report.dart';

/// How far a report has been checked.
enum TrustTier {
  /// Every report as submitted: nobody has checked it.
  unverifiedCommunityReport,

  /// A reviewer recorded a decision with reasons.
  reviewedEvidence,

  /// Reviewed, then confirmed against a cited authoritative published source
  /// by a second, different reviewer.
  verifiedIntelligence,
}

/// Where a report is in moderation.
enum ModerationStatus {
  /// Waiting for a reviewer.
  pending,

  /// Held for a reviewer because it names a high-impact host (FR-28-14).
  held,

  /// Reviewed by one reviewer.
  reviewed,

  /// Verified by a second reviewer against a cited source.
  verified,

  /// Rejected by a reviewer. Not evidence of any tier.
  rejected,
}

/// What a decision did.
enum ModerationAction {
  /// The report entered the queue.
  submitted,

  /// The report entered the queue on hold.
  held,

  /// A reviewer reviewed it.
  reviewed,

  /// A second reviewer verified it.
  verified,

  /// A reviewer rejected it.
  rejected,
}

/// Why a reviewer considers a report reviewed evidence.
enum ReviewReason {
  /// It matches a pattern documented elsewhere.
  matchesKnownPattern,

  /// It contains concrete indicators (a host, a sender's number).
  indicatorsPresent,

  /// Other reports from different reporters are consistent with it.
  consistentReports,

  /// The reviewer read it for personal details and found none.
  personalDetailsChecked,
}

/// An authoritative published source cited for verification.
class SourceCitation {
  /// Creates a citation.
  const SourceCitation({
    required this.publisher,
    required this.title,
    required this.publishedOn,
    required this.retrievedOn,
    required this.reference,
    this.synthetic = false,
  });

  /// Who published it.
  final String publisher;

  /// Its title.
  final String title;

  /// When it was published.
  final DateTime? publishedOn;

  /// When the reviewer retrieved it.
  final DateTime? retrievedOn;

  /// Where it is (a URL or document reference), shown as inert text.
  final String reference;

  /// Whether this is a synthetic citation (development data).
  final bool synthetic;

  /// Whether every field is filled in.
  bool get isComplete =>
      publisher.trim().isNotEmpty &&
      title.trim().isNotEmpty &&
      reference.trim().isNotEmpty &&
      publishedOn != null &&
      retrievedOn != null;
}

/// One recorded moderation decision.
class Decision {
  /// Creates a decision.
  const Decision({
    required this.action,
    required this.at,
    this.reviewer,
    this.reasons = const <ReviewReason>[],
    this.citation,
    this.note,
  });

  /// What it did.
  final ModerationAction action;

  /// When, truncated to the hour.
  final DateTime at;

  /// Who decided (a reviewer pseudonym), or null for submission.
  final String? reviewer;

  /// The review reasons.
  final List<ReviewReason> reasons;

  /// The cited source, for a verification.
  final SourceCitation? citation;

  /// The rejection reason, as the reviewer wrote it.
  final String? note;

  /// The provenance of this decision as evidence.
  Provenance get provenance => Provenance(
        origin: citation != null
            ? EvidenceOrigin.publishedSource
            : EvidenceOrigin.reviewer,
        method: 'moderation-${action.name}',
        version: '1',
        at: at,
      );
}

/// Why a moderation step was refused.
enum ModerationRefusal {
  /// The report is not in a status this step starts from.
  wrongStatus,

  /// A reviewer pseudonym is required.
  noReviewer,

  /// A review needs at least one reason.
  noReasons,

  /// The residual personal-details scan is not clean.
  residualNotClean,

  /// The verifier must differ from the reviewer.
  sameReviewer,

  /// The citation is incomplete.
  incompleteCitation,

  /// A rejection needs a reason.
  noNote,
}

/// A report's moderation state and history.
class ModerationRecord {
  /// Creates a record.
  const ModerationRecord({required this.status, required this.history});

  /// A new record for a report entering the queue at [at].
  factory ModerationRecord.submitted(DateTime at, {required bool held}) =>
      ModerationRecord(
        status: held ? ModerationStatus.held : ModerationStatus.pending,
        history: List.unmodifiable(<Decision>[
          Decision(
            action: held ? ModerationAction.held : ModerationAction.submitted,
            at: truncateToHour(at),
          ),
        ]),
      );

  /// The current status.
  final ModerationStatus status;

  /// Every decision, oldest first.
  final List<Decision> history;

  /// The tier, derived from the status only; null when rejected.
  TrustTier? get tier => switch (status) {
        ModerationStatus.pending ||
        ModerationStatus.held =>
          TrustTier.unverifiedCommunityReport,
        ModerationStatus.reviewed => TrustTier.reviewedEvidence,
        ModerationStatus.verified => TrustTier.verifiedIntelligence,
        ModerationStatus.rejected => null,
      };

  /// The reviewer of the review decision, if any.
  String? get reviewedBy => _last(ModerationAction.reviewed)?.reviewer;

  /// The verifier, if any.
  String? get verifiedBy => _last(ModerationAction.verified)?.reviewer;

  /// The cited source of the verification, if any.
  SourceCitation? get citation => _last(ModerationAction.verified)?.citation;

  /// The review reasons, if reviewed.
  List<ReviewReason> get reasons =>
      _last(ModerationAction.reviewed)?.reasons ?? const <ReviewReason>[];

  /// The rejection note, if rejected.
  String? get rejectionNote => _last(ModerationAction.rejected)?.note;

  Decision? _last(ModerationAction action) {
    for (final d in history.reversed) {
      if (d.action == action) {
        return d;
      }
    }
    return null;
  }

  ModerationRecord _with(ModerationStatus status, Decision decision) =>
      ModerationRecord(
        status: status,
        history: List.unmodifiable(<Decision>[...history, decision]),
      );

  /// Marks the report reviewed evidence (FR-28-10).
  ///
  /// Allowed from pending or held, with a reviewer, at least one reason, and
  /// a clean residual scan of the report's text.
  ModerationStep review({
    required String reviewer,
    required List<ReviewReason> reasons,
    required bool residualClean,
    required DateTime at,
  }) {
    if (status != ModerationStatus.pending && status != ModerationStatus.held) {
      return const ModerationStep.refused(ModerationRefusal.wrongStatus);
    }
    if (reviewer.trim().isEmpty) {
      return const ModerationStep.refused(ModerationRefusal.noReviewer);
    }
    if (reasons.isEmpty) {
      return const ModerationStep.refused(ModerationRefusal.noReasons);
    }
    if (!residualClean) {
      return const ModerationStep.refused(ModerationRefusal.residualNotClean);
    }
    return ModerationStep.done(
      _with(
        ModerationStatus.reviewed,
        Decision(
          action: ModerationAction.reviewed,
          at: truncateToHour(at),
          reviewer: reviewer,
          reasons: List.unmodifiable(reasons),
        ),
      ),
    );
  }

  /// Marks the report verified intelligence (FR-28-10).
  ///
  /// Allowed from reviewed only, by a reviewer other than the one who
  /// reviewed it, with a complete citation.
  ModerationStep verify({
    required String reviewer,
    required SourceCitation citation,
    required DateTime at,
  }) {
    if (status != ModerationStatus.reviewed) {
      return const ModerationStep.refused(ModerationRefusal.wrongStatus);
    }
    if (reviewer.trim().isEmpty) {
      return const ModerationStep.refused(ModerationRefusal.noReviewer);
    }
    if (reviewer == reviewedBy) {
      return const ModerationStep.refused(ModerationRefusal.sameReviewer);
    }
    if (!citation.isComplete) {
      return const ModerationStep.refused(
        ModerationRefusal.incompleteCitation,
      );
    }
    return ModerationStep.done(
      _with(
        ModerationStatus.verified,
        Decision(
          action: ModerationAction.verified,
          at: truncateToHour(at),
          reviewer: reviewer,
          citation: citation,
        ),
      ),
    );
  }

  /// Rejects the report: it is no longer evidence of any tier.
  ModerationStep reject({
    required String reviewer,
    required String note,
    required DateTime at,
  }) {
    if (status == ModerationStatus.rejected) {
      return const ModerationStep.refused(ModerationRefusal.wrongStatus);
    }
    if (reviewer.trim().isEmpty) {
      return const ModerationStep.refused(ModerationRefusal.noReviewer);
    }
    if (note.trim().isEmpty) {
      return const ModerationStep.refused(ModerationRefusal.noNote);
    }
    return ModerationStep.done(
      _with(
        ModerationStatus.rejected,
        Decision(
          action: ModerationAction.rejected,
          at: truncateToHour(at),
          reviewer: reviewer,
          note: note.trim(),
        ),
      ),
    );
  }
}

/// The outcome of a moderation step: a new record, or a refusal.
class ModerationStep {
  /// A step that was applied.
  const ModerationStep.done(ModerationRecord this.record) : refusal = null;

  /// A step that was refused.
  const ModerationStep.refused(ModerationRefusal this.refusal) : record = null;

  /// The new record, when applied.
  final ModerationRecord? record;

  /// The reason, when refused.
  final ModerationRefusal? refusal;

  /// Whether it was applied.
  bool get applied => record != null;
}
