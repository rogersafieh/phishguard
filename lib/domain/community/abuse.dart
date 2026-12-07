// Feature 008, T817: abuse controls for the development queue (FR-28-14).
//
// The limits are development values (research R5), applied per random
// reporter pseudonym held in memory. Submission instants are kept here, in
// memory, only to apply the limits; they are not part of any report.

import 'package:phishguard/domain/community/report.dart';
import 'package:phishguard/domain/community/sanitiser.dart';

/// The limits applied to submissions.
class AbusePolicy {
  /// Creates a policy; the defaults are the spec's values (FR-28-14).
  const AbusePolicy({
    this.shortWindow = const Duration(minutes: 10),
    this.shortMax = 3,
    this.dayMax = 10,
    this.minContent = 20,
    this.maxLength = kMaxReportLength,
    this.burstWindow = const Duration(minutes: 10),
    this.burstCount = 5,
  });

  /// The short rate-limit window.
  final Duration shortWindow;

  /// Submissions allowed per reporter in [shortWindow].
  final int shortMax;

  /// Submissions allowed per reporter in 24 hours.
  final int dayMax;

  /// Letters and digits required outside placeholders.
  final int minContent;

  /// The longest text accepted.
  final int maxLength;

  /// The window in which [burstCount] reports flag a campaign.
  final Duration burstWindow;

  /// Reports in [burstWindow] that flag a campaign as a burst.
  final int burstCount;
}

/// Why a submission was refused.
enum SubmissionRefusal {
  /// Too little content is left once personal details are removed.
  tooLittleContent,

  /// The text is longer than the limit.
  tooLong,

  /// The text still holds a personal detail that was not kept as allowed.
  unresolvedPersonalDetails,

  /// The reporter reached the short-window limit.
  rateLimitShort,

  /// The reporter reached the daily limit.
  rateLimitDaily,
}

/// Something a moderator should know about a report or a campaign.
enum AbuseFlag {
  /// The same reporter already submitted a duplicate of it.
  repeatFromSameReporter,

  /// It names a high-impact host, so it is held for review.
  highImpactHost,

  /// Many reports in its campaign arrived within a short window.
  burst,
}

/// Applies the policy to submissions.
class SubmissionGuard {
  /// Creates a guard over [highImpactHosts] (normalised hosts).
  SubmissionGuard({
    this.policy = const AbusePolicy(),
    Set<String> highImpactHosts = const <String>{},
    this.sanitiser = const Sanitiser(),
  }) : highImpactHosts = Set.unmodifiable(highImpactHosts);

  /// The limits.
  final AbusePolicy policy;

  /// Hosts whose reports are held for review. No host is ever exempted from
  /// being reported because it is official (constitution, FR-28 clause 8).
  final Set<String> highImpactHosts;

  /// The sanitiser for the residual scan.
  final Sanitiser sanitiser;

  final Map<String, List<DateTime>> _times = <String, List<DateTime>>{};

  /// Why [report] may not be queued at [now], or null when it may.
  SubmissionRefusal? check(CommunityReport report, DateTime now) {
    if (report.text.length > policy.maxLength) {
      return SubmissionRefusal.tooLong;
    }
    if (contentLength(report.text) < policy.minContent) {
      return SubmissionRefusal.tooLittleContent;
    }
    final kept = report.keptValues;
    final sender = report.claimedSender ?? '';
    if (sanitiser.residualIssues(report.text, kept).isNotEmpty ||
        sanitiser.residualIssues(sender, const <String>{}).isNotEmpty) {
      return SubmissionRefusal.unresolvedPersonalDetails;
    }
    final times = _recent(report.reporter, now);
    final inShort =
        times.where((t) => now.difference(t) < policy.shortWindow).length;
    if (inShort >= policy.shortMax) {
      return SubmissionRefusal.rateLimitShort;
    }
    if (times.length >= policy.dayMax) {
      return SubmissionRefusal.rateLimitDaily;
    }
    return null;
  }

  /// Records an accepted submission by [reporter] at [now].
  void record(String reporter, DateTime now) {
    _recent(reporter, now).add(now);
  }

  List<DateTime> _recent(String reporter, DateTime now) {
    final times = _times.putIfAbsent(reporter, () => <DateTime>[])
      ..removeWhere((t) => now.difference(t) >= const Duration(hours: 24));
    return times;
  }

  /// Whether any host indicator equals a high-impact host or is under one.
  bool namesHighImpactHost(List<Indicator> indicators) {
    for (final indicator in indicators) {
      if (indicator.kind != IndicatorKind.host) {
        continue;
      }
      for (final host in highImpactHosts) {
        if (indicator.value == host || indicator.value.endsWith('.$host')) {
          return true;
        }
      }
    }
    return false;
  }
}
