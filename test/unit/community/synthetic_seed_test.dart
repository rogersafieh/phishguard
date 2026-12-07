// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 008, T827: the synthetic seed groups as designed (FR-28-13, -16).

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/community/abuse.dart';
import 'package:phishguard/domain/community/campaigns.dart';
import 'package:phishguard/domain/community/moderation.dart';
import 'package:phishguard/domain/community/sanitiser.dart';
import 'package:phishguard/features/community/community_providers.dart';

import '../../../dev/community/synthetic_reports.dart';

void main() {
  final queue = seededDevQueue();
  final campaigns = {for (final c in queue.campaigns()) c.id: c};
  ModerationStatus status(String id) => queue.entryById(id)!.record.status;

  test('every report is synthetic and has no unresolved personal detail', () {
    const sanitiser = Sanitiser();
    for (final r in syntheticReports()) {
      expect(r.synthetic, isTrue);
      expect(sanitiser.residualIssues(r.text, r.keptValues), isEmpty, reason: r.reportId);
    }
  });

  test('campaign A: four reports, three distinct reporters, one per tier', () {
    final a = campaigns['campaign-syn-a1']!;
    expect(a.host, 'parcel-il.example');
    expect(a.reportIds, ['syn-a1', 'syn-a2', 'syn-a3', 'syn-a4']);
    expect(a.distinctReporters, 3);
    expect(a.reportersByTier, {
      TrustTier.unverifiedCommunityReport: 1,
      TrustTier.reviewedEvidence: 1,
      TrustTier.verifiedIntelligence: 1,
    });
    expect(a.flags, contains(AbuseFlag.repeatFromSameReporter));
    final repeat = queue.entryById('syn-a3')!;
    expect(repeat.duplicates.first.kind, DuplicateKind.exact);
    expect(repeat.duplicates.first.sameReporter, isTrue);
  });

  test('the verified report was verified by a second reviewer with a synthetic citation', () {
    final record = queue.entryById('syn-a4')!.record;
    expect(record.status, ModerationStatus.verified);
    expect(record.reviewedBy, kReviewerA);
    expect(record.verifiedBy, kReviewerB);
    expect(record.citation!.synthetic, isTrue);
  });

  test('campaigns B and C; C is linked by the kept phone only', () {
    expect(campaigns['campaign-syn-b1']!.reportIds, ['syn-b1', 'syn-b2']);
    final c = campaigns['campaign-syn-c1']!;
    expect(c.host, isNull);
    expect(c.sharedIndicators, ['phone:0500000001']);
  });

  test('D is held; F is rejected and outside every campaign', () {
    expect(status('syn-d1'), ModerationStatus.held);
    expect(queue.entryById('syn-d1')!.flags, contains(AbuseFlag.highImpactHost));
    expect(status('syn-f1'), ModerationStatus.rejected);
    expect(campaigns.values.expand((c) => c.reportIds), isNot(contains('syn-f1')));
    expect(campaigns, hasLength(6));
  });
}
