// Feature 008, T818: the in-memory development queue (FR-28-05, -15, -17).
//
// The only destination a report has in this phase. It lives in the app's
// memory, makes no network request and writes nothing, so it is gone when the
// process ends. Adding a network destination or storage requires G-008-R
// (PRD Amendment 006 §D).

import 'package:phishguard/domain/community/abuse.dart';
import 'package:phishguard/domain/community/campaigns.dart';
import 'package:phishguard/domain/community/moderation.dart';
import 'package:phishguard/domain/community/report.dart';
import 'package:phishguard/domain/community/sanitiser.dart';
import 'package:phishguard/domain/community/similarity.dart';

/// The outcome of a submission.
sealed class SubmissionResult {
  const SubmissionResult();
}

/// The report was queued.
class SubmissionAccepted extends SubmissionResult {
  /// Creates the accepted result.
  const SubmissionAccepted(this.entry);

  /// The new queue entry.
  final QueueEntry entry;
}

/// The report was not queued.
class SubmissionRefused extends SubmissionResult {
  /// Creates the refused result.
  const SubmissionRefused(this.reason);

  /// Why.
  final SubmissionRefusal reason;
}

/// The development queue.
class DevReportQueue {
  /// Creates an empty queue.
  DevReportQueue({
    Set<String> highImpactHosts = const <String>{},
    AbusePolicy policy = const AbusePolicy(),
    this.sanitiser = const Sanitiser(),
  }) : guard = SubmissionGuard(
          policy: policy,
          highImpactHosts: highImpactHosts,
          sanitiser: sanitiser,
        );

  /// The abuse guard.
  final SubmissionGuard guard;

  /// The sanitiser for residual scans.
  final Sanitiser sanitiser;

  final List<QueueEntry> _entries = <QueueEntry>[];

  /// Every entry, in queue order.
  List<QueueEntry> get entries => List.unmodifiable(_entries);

  /// The entry for [reportId], or null.
  QueueEntry? entryById(String reportId) {
    for (final e in _entries) {
      if (e.report.reportId == reportId) {
        return e;
      }
    }
    return null;
  }

  /// Submits a user's report at [now], after the abuse checks.
  SubmissionResult submit(CommunityReport report, DateTime now) {
    final refusal = guard.check(report, now);
    if (refusal != null) {
      return SubmissionRefused(refusal);
    }
    guard.record(report.reporter, now);
    return SubmissionAccepted(_enqueue(report, now));
  }

  /// Adds a synthetic report (development seed data only), without the rate
  /// limits. Throws when [report] is not marked synthetic.
  QueueEntry addSynthetic(CommunityReport report, DateTime at) {
    if (!report.synthetic) {
      throw ArgumentError.value(report.reportId, 'report', 'not synthetic');
    }
    return _enqueue(report, at);
  }

  QueueEntry _enqueue(CommunityReport report, DateTime now) {
    final fingerprint = TextFingerprint.of(report.text);
    final duplicates = findDuplicates(fingerprint, report.reporter, _entries);
    final held = guard.namesHighImpactHost(report.indicators);
    final entry = QueueEntry(
      report: report,
      fingerprint: fingerprint,
      record: ModerationRecord.submitted(now, held: held),
      queuedAt: now,
      flags: Set.unmodifiable(<AbuseFlag>{
        if (duplicates.any((d) => d.sameReporter))
          AbuseFlag.repeatFromSameReporter,
        if (held) AbuseFlag.highImpactHost,
      }),
      duplicates: duplicates,
    );
    _entries.add(entry);
    return entry;
  }

  /// Withdraws [reportId] if [reporter] submitted it: it is deleted, and no
  /// other entry keeps a reference to it (FR-28-15).
  bool withdraw(String reportId, String reporter) {
    final index = _entries.indexWhere(
      (e) =>
          e.report.reportId == reportId &&
          e.report.reporter == reporter &&
          !e.report.synthetic,
    );
    if (index < 0) {
      return false;
    }
    _entries.removeAt(index);
    for (var i = 0; i < _entries.length; i++) {
      _entries[i] = _entries[i].withoutDuplicateOf(reportId);
    }
    return true;
  }

  /// Records a review; the residual scan is run here, on the report's text.
  ModerationStep review(
    String reportId, {
    required String reviewer,
    required List<ReviewReason> reasons,
    required DateTime at,
  }) =>
      _apply(reportId, (entry) {
        final clean = sanitiser
            .residualIssues(entry.report.text, entry.report.keptValues)
            .isEmpty;
        return entry.record.review(
          reviewer: reviewer,
          reasons: reasons,
          residualClean: clean,
          at: at,
        );
      });

  /// Records a verification.
  ModerationStep verify(
    String reportId, {
    required String reviewer,
    required SourceCitation citation,
    required DateTime at,
  }) =>
      _apply(
        reportId,
        (entry) =>
            entry.record.verify(reviewer: reviewer, citation: citation, at: at),
      );

  /// Records a rejection.
  ModerationStep reject(
    String reportId, {
    required String reviewer,
    required String note,
    required DateTime at,
  }) =>
      _apply(
        reportId,
        (entry) => entry.record.reject(reviewer: reviewer, note: note, at: at),
      );

  ModerationStep _apply(
    String reportId,
    ModerationStep Function(QueueEntry entry) step,
  ) {
    final index = _entries.indexWhere((e) => e.report.reportId == reportId);
    if (index < 0) {
      return const ModerationStep.refused(ModerationRefusal.wrongStatus);
    }
    final result = step(_entries[index]);
    final record = result.record;
    if (record != null) {
      _entries[index] = _entries[index].withRecord(record);
    }
    return result;
  }

  /// The campaigns over the current entries.
  List<Campaign> campaigns() => groupCampaigns(_entries, policy: guard.policy);
}
