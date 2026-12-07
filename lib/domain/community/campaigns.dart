// Feature 008, T816: duplicates and campaign grouping (FR-28-12, -13;
// research R5).
//
// A campaign is explained by its links (shared indicators, similar wording)
// and measured in distinct reporters per tier. It never has a score, and its
// size never changes any report's tier (constitution, FR-28 clauses 6 and 7).

import 'package:phishguard/domain/community/abuse.dart';
import 'package:phishguard/domain/community/moderation.dart';
import 'package:phishguard/domain/community/report.dart';
import 'package:phishguard/domain/community/similarity.dart';

/// How close a duplicate is.
enum DuplicateKind {
  /// The same normalised text.
  exact,

  /// Similarity at or above [kNearDuplicateThreshold].
  near,
}

/// A report that another report duplicates.
class DuplicateMatch {
  /// Creates a duplicate match.
  const DuplicateMatch({
    required this.otherReportId,
    required this.kind,
    required this.similarity,
    required this.sameReporter,
  });

  /// The earlier report.
  final String otherReportId;

  /// Exact or near.
  final DuplicateKind kind;

  /// The similarity, in [0, 1].
  final double similarity;

  /// Whether both came from the same reporter (counted once).
  final bool sameReporter;
}

/// One report in the development queue.
class QueueEntry {
  /// Creates an entry.
  const QueueEntry({
    required this.report,
    required this.fingerprint,
    required this.record,
    required this.queuedAt,
    this.flags = const <AbuseFlag>{},
    this.duplicates = const <DuplicateMatch>[],
  });

  /// The report.
  final CommunityReport report;

  /// Its fingerprint.
  final TextFingerprint fingerprint;

  /// Its moderation state.
  final ModerationRecord record;

  /// When it entered the queue (memory only; used for the burst flag).
  final DateTime queuedAt;

  /// Its abuse flags.
  final Set<AbuseFlag> flags;

  /// The earlier reports it duplicates.
  final List<DuplicateMatch> duplicates;

  /// The same entry with a new moderation record.
  QueueEntry withRecord(ModerationRecord value) => QueueEntry(
        report: report,
        fingerprint: fingerprint,
        record: value,
        queuedAt: queuedAt,
        flags: flags,
        duplicates: duplicates,
      );

  /// The same entry without any duplicate match to [reportId].
  QueueEntry withoutDuplicateOf(String reportId) => QueueEntry(
        report: report,
        fingerprint: fingerprint,
        record: record,
        queuedAt: queuedAt,
        flags: flags,
        duplicates: List.unmodifiable(
          duplicates.where((d) => d.otherReportId != reportId),
        ),
      );
}

/// The duplicates of a new report among [earlier] entries.
List<DuplicateMatch> findDuplicates(
  TextFingerprint fingerprint,
  String reporter,
  Iterable<QueueEntry> earlier,
) {
  final matches = <DuplicateMatch>[];
  for (final entry in earlier) {
    if (entry.record.status == ModerationStatus.rejected) {
      continue;
    }
    final exact = entry.fingerprint.exact == fingerprint.exact;
    final similarity = fingerprint.similarity(entry.fingerprint);
    if (exact || similarity >= kNearDuplicateThreshold) {
      matches.add(
        DuplicateMatch(
          otherReportId: entry.report.reportId,
          kind: exact ? DuplicateKind.exact : DuplicateKind.near,
          similarity: similarity,
          sameReporter: entry.report.reporter == reporter,
        ),
      );
    }
  }
  return List.unmodifiable(matches);
}

/// A group of reports linked by shared indicators or similar wording.
class Campaign {
  /// Creates a campaign.
  const Campaign({
    required this.id,
    required this.host,
    required this.reportIds,
    required this.sharedIndicators,
    required this.reportersByTier,
    required this.distinctReporters,
    required this.reportCount,
    required this.flags,
  });

  /// A stable identifier: `campaign-` and its first report's id.
  final String id;

  /// Its most common host, or null when it is grouped by wording only.
  final String? host;

  /// Its reports, in queue order.
  final List<String> reportIds;

  /// Indicator keys (`kind:value`) found in two or more of its reports.
  final List<String> sharedIndicators;

  /// Distinct reporters with at least one report in each tier.
  final Map<TrustTier, int> reportersByTier;

  /// Distinct reporters overall.
  final int distinctReporters;

  /// Reports, counting duplicates.
  final int reportCount;

  /// Its flags (held reports, repeats, burst).
  final Set<AbuseFlag> flags;
}

/// Groups the non-rejected [entries] into campaigns (union-find).
///
/// Two reports are linked when they share an indicator (host, kept phone or
/// e-mail) or their similarity is at least [kCampaignThreshold].
List<Campaign> groupCampaigns(
  List<QueueEntry> entries, {
  AbusePolicy policy = const AbusePolicy(),
}) {
  final live = [
    for (final e in entries)
      if (e.record.status != ModerationStatus.rejected) e,
  ];
  final parent = List<int>.generate(live.length, (i) => i);
  int find(int i) {
    var x = i;
    while (parent[x] != x) {
      parent[x] = parent[parent[x]];
      x = parent[x];
    }
    return x;
  }

  void union(int a, int b) {
    final ra = find(a);
    final rb = find(b);
    if (ra != rb) {
      parent[rb < ra ? ra : rb] = rb < ra ? rb : ra;
    }
  }

  for (var i = 0; i < live.length; i++) {
    final keys = {for (final x in live[i].report.indicators) x.key};
    for (var j = i + 1; j < live.length; j++) {
      final shares = live[j].report.indicators.any((x) => keys.contains(x.key));
      if (shares ||
          live[i].fingerprint.similarity(live[j].fingerprint) >=
              kCampaignThreshold) {
        union(i, j);
      }
    }
  }

  final groups = <int, List<QueueEntry>>{};
  for (var i = 0; i < live.length; i++) {
    groups.putIfAbsent(find(i), () => <QueueEntry>[]).add(live[i]);
  }

  return [
    for (final members in groups.values) _campaign(members, policy),
  ];
}

Campaign _campaign(List<QueueEntry> members, AbusePolicy policy) {
  final indicatorReports = <String, int>{};
  final hostCounts = <String, int>{};
  for (final member in members) {
    for (final indicator in member.report.indicators) {
      indicatorReports.update(indicator.key, (n) => n + 1, ifAbsent: () => 1);
      if (indicator.kind == IndicatorKind.host) {
        hostCounts.update(indicator.value, (n) => n + 1, ifAbsent: () => 1);
      }
    }
  }
  String? host;
  var best = 0;
  for (final e in hostCounts.entries) {
    if (e.value > best) {
      best = e.value;
      host = e.key;
    }
  }

  final reportersByTier = <TrustTier, Set<String>>{
    for (final tier in TrustTier.values) tier: <String>{},
  };
  final reporters = <String>{};
  final flags = <AbuseFlag>{};
  for (final member in members) {
    final tier = member.record.tier;
    if (tier != null) {
      reportersByTier[tier]!.add(member.report.reporter);
    }
    reporters.add(member.report.reporter);
    flags.addAll(member.flags);
  }
  if (_hasBurst(members, policy)) {
    flags.add(AbuseFlag.burst);
  }

  return Campaign(
    id: 'campaign-${members.first.report.reportId}',
    host: host,
    reportIds: List.unmodifiable([for (final m in members) m.report.reportId]),
    sharedIndicators: List.unmodifiable([
      for (final e in indicatorReports.entries)
        if (e.value >= 2) e.key,
    ]),
    reportersByTier: Map.unmodifiable({
      for (final e in reportersByTier.entries) e.key: e.value.length,
    }),
    distinctReporters: reporters.length,
    reportCount: members.length,
    flags: Set.unmodifiable(flags),
  );
}

bool _hasBurst(List<QueueEntry> members, AbusePolicy policy) {
  final times = [for (final m in members) m.queuedAt]..sort();
  for (var i = 0; i + policy.burstCount - 1 < times.length; i++) {
    if (times[i + policy.burstCount - 1].difference(times[i]) <
        policy.burstWindow) {
      return true;
    }
  }
  return false;
}
