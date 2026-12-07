// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 008, T829: the development moderation tool (FR-28-09 to -13, -16;
// SC-02, SC-04). Synthetic reports only.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/community/moderation.dart';

import '../../support/harness.dart';
import 'community_support.dart';

Future<void> openModeration(WidgetTester tester) async {
  await tapScrolled(tester, find.byKey(const Key('community-dev-moderation')));
}

Future<void> openReport(WidgetTester tester, String id) async {
  await tapScrolled(tester, find.byKey(Key('moderation-report-$id')));
}

ModerationStatus statusOf(WidgetTester tester, String id) => queueEntries(tester)
    .firstWhere((e) => e.report.reportId == id)
    .record
    .status;

String? outcome(WidgetTester tester) {
  final bar = find.byKey(const Key('moderation-outcome'));
  if (bar.evaluate().isEmpty) {
    return null;
  }
  return tester
      .widget<Text>(find.descendant(of: bar, matching: find.byType(Text)))
      .data;
}

Future<void> chooseReviewer(WidgetTester tester, String key) async {
  await tapScrolled(tester, find.byKey(Key(key)));
}

void main() {
  testWidgets('campaigns, per-tier counts, synthetic labels, no score',
      (tester) async {
    await startCommunity(tester);
    await openModeration(tester);
    expect(find.text(he.moderationBanner), findsOneWidget);
    expect(find.text(he.moderationCampaignNoScore), findsOneWidget);
    final a = find.byKey(const Key('campaign-syn-a1'));
    expect(a, findsOneWidget);
    expect(
      find.descendant(of: a, matching: find.text(he.moderationCampaignCounts(4, 3))),
      findsOneWidget,
    );
    expect(
      find.descendant(of: a, matching: find.text(he.moderationCampaignTiers(1, 1, 1))),
      findsOneWidget,
    );
    expect(find.descendant(of: a, matching: find.text(he.moderationFlagRepeat)), findsWidgets);
    expect(find.byKey(const Key('moderation-synthetic-syn-a1')), findsOneWidget);
    // No percentage or score in a campaign's summary.
    expect(find.descendant(of: a, matching: find.textContaining('%')), findsNothing);
    await expectAccessible(tester);
  });

  testWidgets('review, four-eyes verification with a citation', (tester) async {
    await startCommunity(tester);
    await openModeration(tester);
    await openReport(tester, 'syn-b1');
    expect(find.text(he.tierUnverifiedHint), findsOneWidget);
    // Provenance is shown for each item.
    expect(find.textContaining(he.moderationOriginUserApprovedText), findsOneWidget);
    expect(find.textContaining(he.moderationOriginDeviceExtraction), findsWidgets);
    // The removals are in words, never enum names.
    expect(find.text(he.communityRemovalRow(he.communityCategoryLinkPath, 1)), findsOneWidget);
    expect(find.textContaining('linkPath'), findsNothing);
    await expectAccessible(tester);

    // A review needs at least one reason.
    await tapScrolled(tester, find.byKey(const Key('moderation-review')));
    await tester.tap(find.byKey(const Key('moderation-confirm')));
    await tester.pumpAndSettle();
    expect(outcome(tester), he.moderationRefusedNoReasons);
    expect(statusOf(tester, 'syn-b1'), ModerationStatus.pending);

    await tapScrolled(tester, find.byKey(const Key('moderation-review')));
    await tester.tap(find.byKey(const Key('moderation-reason-indicatorsPresent')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('moderation-confirm')));
    await tester.pumpAndSettle();
    expect(outcome(tester), he.moderationRecorded);
    expect(statusOf(tester, 'syn-b1'), ModerationStatus.reviewed);
    expect(find.text(he.tierReviewedHint), findsOneWidget);

    // The same reviewer cannot verify.
    await tapScrolled(tester, find.byKey(const Key('moderation-verify')));
    await fillCitation(tester);
    expect(outcome(tester), he.moderationRefusedSameReviewer);
    expect(statusOf(tester, 'syn-b1'), ModerationStatus.reviewed);

    // A second reviewer with an incomplete citation cannot either.
    await chooseReviewer(tester, 'moderation-reviewer-b');
    await tapScrolled(tester, find.byKey(const Key('moderation-verify')));
    await fillCitation(tester, published: '');
    expect(outcome(tester), he.moderationRefusedIncompleteCitation);

    await tapScrolled(tester, find.byKey(const Key('moderation-verify')));
    await fillCitation(tester);
    expect(outcome(tester), he.moderationRecorded);
    expect(statusOf(tester, 'syn-b1'), ModerationStatus.verified);
    expect(find.text(he.tierVerifiedHint), findsOneWidget);
    expect(find.textContaining('Synthetic publisher'), findsOneWidget);
    await expectAccessible(tester);
  });

  testWidgets('a rejection needs a reason and leaves the campaigns',
      (tester) async {
    await startCommunity(tester);
    await openModeration(tester);
    await openReport(tester, 'syn-e1');
    await tapScrolled(tester, find.byKey(const Key('moderation-reject')));
    await tester.tap(find.byKey(const Key('moderation-confirm')));
    await tester.pumpAndSettle();
    expect(outcome(tester), he.moderationRefusedNoNote);

    await tapScrolled(tester, find.byKey(const Key('moderation-reject')));
    await tester.enterText(find.byKey(const Key('moderation-reject-note')), 'synthetic test rejection');
    await tester.tap(find.byKey(const Key('moderation-confirm')));
    await tester.pumpAndSettle();
    expect(statusOf(tester, 'syn-e1'), ModerationStatus.rejected);
    expect(find.byKey(const Key('moderation-reject')), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('campaign-syn-e1')), findsNothing);
    expect(find.text(he.moderationRejectedSection), findsOneWidget);
  });

  testWidgets('a submitted report appears unverified, marked as this session',
      (tester) async {
    await startCommunity(tester);
    await tapScrolled(tester, find.byKey(const Key('community-dev-entry')));
    await tester.enterText(
      find.byKey(const Key('report-text')),
      'Your parcel is held at customs. Pay 3.20 ILS today: https://parcel-il.example/fee',
    );
    await tester.pumpAndSettle();
    await tapScrolled(tester, find.byKey(const Key('report-to-review')));
    await tapScrolled(tester, find.byKey(const Key('report-to-confirm')));
    await tapScrolled(tester, find.byKey(const Key('report-consent-box')));
    await tapScrolled(tester, find.byKey(const Key('report-submit')));
    await tapScrolled(tester, find.byKey(const Key('report-open-moderation')));

    final mine = submitted(tester).single.report.reportId;
    final a = find.byKey(const Key('campaign-syn-a1'));
    expect(find.descendant(of: a, matching: find.byKey(Key('moderation-report-$mine'))), findsOneWidget);
    expect(
      find.descendant(of: a, matching: find.text(he.moderationCampaignTiers(2, 1, 1))),
      findsOneWidget,
      reason: 'one more distinct unverified reporter; the tiers do not move',
    );
    expect(find.text(he.moderationThisSession), findsOneWidget);
  });

  testWidgets('English, left to right, and 200% text', (tester) async {
    await startCommunity(tester, language: 'en', textScale: 2);
    await openModeration(tester);
    expect(tester.takeException(), isNull);
    expect(Directionality.of(tester.element(find.text(en.moderationBanner))), TextDirection.ltr);
    await openReport(tester, 'syn-a4');
    expect(tester.takeException(), isNull);
    expect(find.text(en.tierVerifiedHint), findsOneWidget);
    expect(find.textContaining('Synthetic Postal Service'), findsOneWidget);
  });
}

Future<void> fillCitation(WidgetTester tester, {String published = '2026-11-30'}) async {
  final fields = <String, String>{
    'citation-publisher': 'Synthetic publisher (test data)',
    'citation-title': 'Synthetic warning',
    'citation-published': published,
    'citation-retrieved': '2026-12-07',
    'citation-reference': 'https://publisher.example/warning',
  };
  for (final e in fields.entries) {
    await tester.enterText(find.byKey(Key(e.key)), e.value);
  }
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('moderation-confirm')));
  await tester.pumpAndSettle();
}
