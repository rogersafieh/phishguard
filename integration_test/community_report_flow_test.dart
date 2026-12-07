// Dense device steps: one action per line is easier to review than wrapped.
// ignore_for_file: lines_longer_than_80_chars

// Feature 008, T830: FR-28 on a device, in Hebrew and in English.
//
// The real app, router and widgets, with the development routes on and the
// development queue seeded with the SYNTHETIC reports of dev/community. The
// language comes from an in-memory preferences store, so the device's stored
// choice is never touched. Nothing is sent anywhere: the queue lives in this
// test's memory.
//
// Steps: home entry → write → review (removed, kept, edited, unresolved,
// resolved) → confirm (unticked, then ticked) → submitted (unverified) →
// moderation (campaigns) → verified synthetic report → review own report →
// same-reviewer verification refused → back → withdraw.
//
// Screenshots: with `--dart-define=COMMUNITY_SHOTS=true` it prints
// `COMMUNITY_SHOT:<language>-<name>` and holds the view for a few seconds for
// a host-side `adb exec-out screencap`.

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/domain/community/moderation.dart';
import 'package:phishguard/features/community/community_dev_flag.dart';
import 'package:phishguard/features/community/community_providers.dart';
import 'package:phishguard/features/settings/app_language.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';
import 'package:phishguard/l10n/app_localizations_he.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../dev/community/synthetic_reports.dart';
import '../test/support/harness.dart' show offlineSafeOverrides;

const bool kShots = bool.fromEnvironment('COMMUNITY_SHOTS');

const messages = <String, String>{
  'he': 'שלום דנה, החבילה שלך מעוכבת במכס. מספר הזהות 123456782 נדרש לשחרור. '
      'לתשלום: https://parcel-il.example/pay?id=556 או התקשרו 050-0000123',
  'en': 'Hi Dana, your parcel is held at customs. Your ID 123456782 is needed to release it. '
      'Pay here: https://parcel-il.example/pay?id=556 or call 050-0000123',
};

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final language in ['he', 'en']) {
    final t = language == 'he' ? AppLocalizationsHe() : AppLocalizationsEn() as AppLocalizations;

    Future<void> shot(String name) async {
      if (!kShots) return;
      debugPrint('COMMUNITY_SHOT:$language-$name');
      await Future<void>.delayed(const Duration(seconds: 4));
    }

    Future<void> show(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await show(tester, finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Finder key(String k) => find.byKey(Key(k));

    String reviewText(WidgetTester tester) =>
        tester.widget<TextField>(key('report-review-text')).controller!.text;

    testWidgets('$language: report, moderate, withdraw', (tester) async {
      SharedPreferences.setMockInitialValues({uiLanguageKey: language});
      final preferences = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          ...offlineSafeOverrides(),
          languagePreferenceStoreProvider.overrideWithValue(LanguagePreferenceStore(preferences)),
          communityReportsEnabledProvider.overrideWithValue(true),
          devQueueFactoryProvider.overrideWithValue(seededDevQueue),
          communityRandomProvider.overrideWithValue(Random(language.hashCode)),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: PhishGuardApp(router: createAppRouter(communityReports: true)),
        ),
      );
      await tester.pumpAndSettle();
      final expected = language == 'he' ? TextDirection.rtl : TextDirection.ltr;

      // Home: the development entry, with its in-memory notice.
      await show(tester, key('community-dev-moderation'));
      expect(find.text(t.communityDevNotice), findsOneWidget);
      await shot('01-home-dev-entry');

      // Write.
      await tap(tester, key('community-dev-entry'));
      expect(Directionality.of(tester.element(find.text(t.communityStepWrite))), expected);
      await tester.enterText(key('report-text'), messages[language]!);
      await tester.enterText(key('report-claimed-sender'), language == 'he' ? 'דואר' : 'Post');
      await tester.pumpAndSettle();
      await tap(tester, key('report-channel-sms'));
      await show(tester, key('report-text'));
      await shot('02-write');

      // Review: removed by default.
      await tap(tester, key('report-to-review'));
      expect(find.text(t.communityStepReview), findsOneWidget);
      final auto = reviewText(tester);
      for (final secret in ['Dana', 'דנה', '123456782', '556', '050-0000123']) {
        expect(auto, isNot(contains(secret)), reason: secret);
      }
      expect(auto, contains(t.communityPlaceholderIsraeliId));
      await show(tester, find.text(t.communityStepReview));
      await shot('03-review-removed');

      // Keep the sender's phone number.
      final phoneSwitch = find.ancestor(of: find.textContaining('050-0000123'), matching: find.byType(SwitchListTile));
      await tap(tester, phoneSwitch);
      expect(reviewText(tester), contains('050-0000123'));
      await show(tester, find.text(t.communityKeepTitle));
      await shot('04-review-keep');

      // Type a detail back in: it blocks continuing until removed.
      await show(tester, key('report-review-text'));
      await tester.enterText(key('report-review-text'), '${reviewText(tester)} 123456782');
      await tester.pumpAndSettle();
      expect(key('report-unresolved'), findsOneWidget);
      await show(tester, key('report-unresolved'));
      await shot('05-review-unresolved');
      await tap(tester, key('report-remove-unresolved'));
      expect(key('report-unresolved'), findsNothing);
      expect(reviewText(tester), isNot(contains('123456782')));
      await show(tester, find.text(t.communityContainsTitle));
      await shot('06-review-contains');

      // Confirm: the exact report, the destination, unticked consent.
      await tap(tester, key('report-to-confirm'));
      expect(tester.widget<CheckboxListTile>(key('report-consent-box')).value, isFalse);
      await show(tester, find.text(t.communityStepConfirm));
      await shot('07-confirm');
      await tap(tester, key('report-consent-box'));
      await show(tester, key('report-submit'));
      await shot('08-confirm-ticked');

      // Submitted: unverified.
      await tap(tester, key('report-submit'));
      expect(find.text(t.communitySubmittedTitle), findsOneWidget);
      final mine = container.read(devQueueProvider).where((e) => !e.report.synthetic).single;
      expect(mine.record.tier, TrustTier.unverifiedCommunityReport);
      expect(mine.report.text, isNot(contains('123456782')));
      expect(mine.report.text, contains('050-0000123'));
      await shot('09-submitted');

      // Moderation: campaigns with distinct reporters per tier.
      await tap(tester, key('report-open-moderation'));
      expect(find.text(t.moderationBanner), findsOneWidget);
      await shot('10-moderation');
      final campaignA = key('campaign-syn-a1');
      await show(tester, campaignA);
      expect(find.descendant(of: campaignA, matching: find.text(t.moderationCampaignTiers(2, 1, 1))), findsOneWidget);
      await shot('11-campaign-a');

      // The verified synthetic report, with its citation.
      await tap(tester, key('moderation-report-syn-a4'));
      expect(find.text(t.tierVerifiedHint), findsOneWidget);
      await shot('12-detail-verified');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // Review the new report as Reviewer A.
      await tap(tester, key('moderation-report-${mine.report.reportId}'));
      await shot('13-detail-own');
      await tap(tester, key('moderation-review'));
      await tester.tap(key('moderation-reason-indicatorsPresent'));
      await tester.pumpAndSettle();
      await shot('14-review-dialog');
      await tester.tap(key('moderation-confirm'));
      await tester.pumpAndSettle();
      expect(container.read(devQueueProvider.notifier).entry(mine.report.reportId)!.record.status, ModerationStatus.reviewed);

      // Reviewer A cannot also verify it.
      await tap(tester, key('moderation-verify'));
      for (final (k, v) in [
        ('citation-publisher', 'Synthetic publisher (test data)'),
        ('citation-title', 'Synthetic warning'),
        ('citation-published', '2026-11-30'),
        ('citation-retrieved', '2026-12-07'),
        ('citation-reference', 'https://publisher.example/warning'),
      ]) {
        await tester.enterText(key(k), v);
      }
      await tester.pumpAndSettle();
      await tester.tap(key('moderation-confirm'));
      await tester.pumpAndSettle();
      expect(find.text(t.moderationRefusedSameReviewer), findsOneWidget);
      expect(container.read(devQueueProvider.notifier).entry(mine.report.reportId)!.record.status, ModerationStatus.reviewed);
      await shot('15-same-reviewer-refused');

      // Back to the submitted screen; withdraw deletes it everywhere.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(tester, key('report-withdraw'));
      expect(key('report-withdrawn'), findsOneWidget);
      expect(container.read(devQueueProvider).where((e) => !e.report.synthetic), isEmpty);
      await shot('16-withdrawn');
    });
  }
}
