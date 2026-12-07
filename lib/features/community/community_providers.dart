// Feature 008, T821: state for the development reporting and moderation
// workflow. Everything lives in memory for as long as the app's provider
// scope, that is, the app process (FR-28-05, -17).

import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/domain/community/campaigns.dart';
import 'package:phishguard/domain/community/dev_queue.dart';
import 'package:phishguard/domain/community/moderation.dart';
import 'package:phishguard/domain/community/report.dart';

/// The app version recorded in a report's provenance.
const String kCommunityClientVersion = '1.0.0';

/// Synthetic high-impact hosts for the development hold (FR-28-14). Not the
/// FR-25 high-impact set, which is server-side and gated.
const Set<String> kDevHighImpactHosts = <String>{
  'gov-services.example',
  'bank-official.example',
};

/// The first synthetic reviewer of the development tool.
const String kReviewerA = 'Reviewer A';

/// The second synthetic reviewer.
const String kReviewerB = 'Reviewer B';

/// Builds the development queue. It starts empty: the synthetic reports live
/// outside lib/ (dev/community) and are injected only by the development
/// entry point and the tests (FR-28-16).
final devQueueFactoryProvider = Provider<DevReportQueue Function()>(
  (ref) => () => DevReportQueue(highImpactHosts: kDevHighImpactHosts),
);

/// The clock used for submissions and decisions.
final communityClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// The random source for report ids and the reporter pseudonym.
final communityRandomProvider = Provider<Random>((ref) => Random.secure());

/// This process's random reporter pseudonym. It is never the install token
/// and is never derived from it (constitution, FR-28 clause 11).
final reporterPseudonymProvider = Provider<String>((ref) {
  final id = randomId(ref.watch(communityRandomProvider));
  return 'reporter-${id.substring(0, 12)}';
});

/// The development queue's entries; its methods change the queue.
final devQueueProvider = NotifierProvider<DevQueueController, List<QueueEntry>>(
  DevQueueController.new,
);

/// Holds the development queue and publishes its entries after each change.
class DevQueueController extends Notifier<List<QueueEntry>> {
  late DevReportQueue _queue;

  @override
  List<QueueEntry> build() {
    _queue = ref.watch(devQueueFactoryProvider)();
    return _queue.entries;
  }

  DateTime _now() => ref.read(communityClockProvider)();

  /// Submits [report] (FR-28-07).
  SubmissionResult submit(CommunityReport report) {
    final result = _queue.submit(report, _now());
    state = _queue.entries;
    return result;
  }

  /// Withdraws a report this reporter submitted (FR-28-15).
  bool withdraw(String reportId, String reporter) {
    final done = _queue.withdraw(reportId, reporter);
    state = _queue.entries;
    return done;
  }

  /// Records a review.
  ModerationStep review(
    String reportId, {
    required String reviewer,
    required List<ReviewReason> reasons,
  }) =>
      _publish(
        _queue.review(
          reportId,
          reviewer: reviewer,
          reasons: reasons,
          at: _now(),
        ),
      );

  /// Records a verification.
  ModerationStep verify(
    String reportId, {
    required String reviewer,
    required SourceCitation citation,
  }) =>
      _publish(
        _queue.verify(
          reportId,
          reviewer: reviewer,
          citation: citation,
          at: _now(),
        ),
      );

  /// Records a rejection.
  ModerationStep reject(
    String reportId, {
    required String reviewer,
    required String note,
  }) =>
      _publish(
        _queue.reject(reportId, reviewer: reviewer, note: note, at: _now()),
      );

  ModerationStep _publish(ModerationStep step) {
    state = _queue.entries;
    return step;
  }

  /// The campaigns over the current entries.
  List<Campaign> campaigns() => _queue.campaigns();

  /// The entry for [reportId], or null.
  QueueEntry? entry(String reportId) => _queue.entryById(reportId);
}

/// The reviewer the development tool is acting as.
final actingReviewerProvider =
    NotifierProvider<ActingReviewer, String>(ActingReviewer.new);

/// Holds the acting reviewer.
class ActingReviewer extends Notifier<String> {
  @override
  String build() => kReviewerA;

  /// Acts as [reviewer] from now on.
  // A notifier method, not a setter, so call sites read as an action.
  // ignore: use_setters_to_change_properties
  void select(String reviewer) => state = reviewer;
}
