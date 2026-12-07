// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 008, T826: the "Report a scam" development flow (FR-28-01 to -08,
// -14, -15, -19; SC-01, SC-03, SC-05, SC-06). Synthetic text only.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/domain/community/moderation.dart';
import 'package:phishguard/domain/community/sensitive_info.dart';

import '../../support/harness.dart';
import 'community_support.dart';

const message =
    'שלום דנה, החבילה שלך מעוכבת במכס. מספר הזהות 123456782 נדרש לשחרור. '
    'לתשלום: https://parcel-il.example/pay?id=556 או התקשרו 050-0000123';

Future<void> openReport(WidgetTester tester) async {
  await tapScrolled(tester, find.byKey(const Key('community-dev-entry')));
}

Future<void> writeAndReview(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('report-text')), text);
  await tester.pumpAndSettle();
  await tapScrolled(tester, find.byKey(const Key('report-to-review')));
}

String reviewText(WidgetTester tester) => tester
    .widget<TextField>(find.byKey(const Key('report-review-text')))
    .controller!
    .text;

Finder keepSwitchFor(String value) => find.ancestor(
      of: find.textContaining(value),
      matching: find.byType(SwitchListTile),
    );

void main() {
  testWidgets('the entry is absent unless FR-28 is enabled', (tester) async {
    await startCommunity(tester, enabled: false);
    expect(find.byKey(const Key('community-dev-entry')), findsNothing);
    expect(find.byKey(const Key('community-dev-moderation')), findsNothing);
  });

  testWidgets('a full report: removal, keep, review, consent, submit, withdraw',
      (tester) async {
    await startCommunity(tester);
    expect(find.text(he.communityDevNotice), findsOneWidget);
    await openReport(tester);
    expect(find.text(he.communityStepWrite), findsOneWidget);
    await expectAccessible(tester);

    await tapScrolled(tester, find.byKey(const Key('report-channel-whatsapp')));
    await writeAndReview(tester, message);

    // Removed by default; only categories and counts are listed.
    expect(find.text(he.communityStepReview), findsOneWidget);
    for (final c in [
      SensitiveCategory.personName,
      SensitiveCategory.israeliId,
      SensitiveCategory.linkQuery,
      SensitiveCategory.phone,
      SensitiveCategory.linkPath,
    ]) {
      expect(find.byKey(Key('report-removal-${c.name}')), findsOneWidget);
    }
    final auto = reviewText(tester);
    for (final value in ['דנה', '123456782', '556', '050-0000123', '/pay']) {
      expect(auto, isNot(contains(value)), reason: value);
    }
    expect(auto, contains(he.communityPlaceholderIsraeliId));
    expect(auto, contains('parcel-il.example'));
    expect(find.text(he.communityTierNotice), findsOneWidget);
    await expectAccessible(tester);

    // The reporter keeps the sender's phone number.
    await tapScrolled(tester, keepSwitchFor('050-0000123'));
    expect(reviewText(tester), contains('050-0000123'));
    expect(find.byKey(const Key('report-removal-phone')), findsNothing);

    await tapScrolled(tester, find.byKey(const Key('report-to-confirm')));
    expect(find.text(he.communityStepConfirm), findsOneWidget);
    expect(find.text(he.communityConfirmDestination), findsOneWidget);
    // Consent is never pre-ticked; submit is disabled until it is ticked.
    final box = tester.widget<CheckboxListTile>(
      find.byKey(const Key('report-consent-box')),
    );
    expect(box.value, isFalse);
    expect(pressHandler(tester, 'report-submit'), isNull);
    expect(submitted(tester), isEmpty, reason: 'nothing before consent');
    await expectAccessible(tester);

    await tapScrolled(tester, find.byKey(const Key('report-consent-box')));
    expect(pressHandler(tester, 'report-submit'), isNotNull);
    await tapScrolled(tester, find.byKey(const Key('report-submit')));

    expect(find.text(he.communitySubmittedTitle), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('report-submitted-tier')),
        matching: find.byKey(const Key('tier-badge')),
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(he.tierUnverified), findsWidgets);
    final entry = submitted(tester).single;
    final report = entry.report;
    expect(entry.record.tier, TrustTier.unverifiedCommunityReport);
    expect(report.channel.name, 'whatsapp');
    expect(report.text, isNot(contains('123456782')));
    expect(report.text, isNot(contains('דנה')));
    expect(report.text, contains('050-0000123'));
    expect(report.indicators.map((i) => i.key), containsAll(['host:parcel-il.example', 'phone:0500000123']));
    expect(report.createdAtHour, DateTime.utc(2026, 12, 7, 14));
    expect(report.consent.destination.name, 'localDevQueue');
    expect(report.toJson().toString(), isNot(contains('123456782')));
    await expectAccessible(tester);

    await tapScrolled(tester, find.byKey(const Key('report-withdraw')));
    expect(find.byKey(const Key('report-withdrawn')), findsOneWidget);
    expect(submitted(tester), isEmpty);
  });

  testWidgets('the confirm step isolates links for display only; the report is unchanged (T900)',
      (tester) async {
    await startCommunity(tester);
    await openReport(tester);
    await writeAndReview(tester, message);
    final approved = reviewText(tester);
    expect(approved, isNot(contains(RegExp('[\u2066-\u2069]'))), reason: 'the editable text has no marks');

    await tapScrolled(tester, find.byKey(const Key('report-to-confirm')));
    final shown = tester.widget<Text>(find.byKey(const Key('report-confirm-text'))).data!;
    expect(shown, isolateForDisplay(approved));
    expect(shown, contains('${String.fromCharCode(0x2066)}https://parcel-il.example/'));

    await tapScrolled(tester, find.byKey(const Key('report-consent-box')));
    await tapScrolled(tester, find.byKey(const Key('report-submit')));
    final report = submitted(tester).single.report;
    expect(report.text, approved);
    expect(report.toJson().toString(), isNot(contains(RegExp('[\u2066-\u2069\u00A0]'))));
  });

  testWidgets('a detail typed back in blocks continuing until removed',
      (tester) async {
    await startCommunity(tester);
    await openReport(tester);
    await writeAndReview(tester, message);
    final edited = '${reviewText(tester)} ת"ז 123456782';
    await tester.enterText(find.byKey(const Key('report-review-text')), edited);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-unresolved')), findsOneWidget);
    expect(pressHandler(tester, 'report-to-confirm'), isNull);
    // Once the text is edited, the keep choices are frozen.
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile).first).onChanged, isNull);
    expect(find.byKey(const Key('report-reset-automatic')), findsOneWidget);

    await tapScrolled(tester, find.byKey(const Key('report-remove-unresolved')));
    expect(find.byKey(const Key('report-unresolved')), findsNothing);
    expect(reviewText(tester), isNot(contains('123456782')));
    expect(pressHandler(tester, 'report-to-confirm'), isNotNull);

    await tapScrolled(tester, find.byKey(const Key('report-reset-automatic')));
    expect(find.byKey(const Key('report-reset-automatic')), findsNothing);
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile).first).onChanged, isNotNull);
  });

  testWidgets('too little content left: cannot continue', (tester) async {
    await startCommunity(tester);
    await openReport(tester);
    await writeAndReview(tester, 'שלום דנה 050-0000123');
    expect(find.text(he.communityTooLittle(20)), findsOneWidget);
    expect(pressHandler(tester, 'report-to-confirm'), isNull);
  });

  testWidgets('an empty message is refused on the first step', (tester) async {
    await startCommunity(tester);
    await openReport(tester);
    await tapScrolled(tester, find.byKey(const Key('report-to-review')));
    expect(find.text(he.communityTextEmpty), findsOneWidget);
    expect(find.text(he.communityStepWrite), findsOneWidget);
  });

  testWidgets('back keeps the message; cancel unticks consent', (tester) async {
    await startCommunity(tester);
    await openReport(tester);
    await writeAndReview(tester, message);
    await tapScrolled(tester, find.byKey(const Key('report-to-confirm')));
    await tapScrolled(tester, find.byKey(const Key('report-consent-box')));
    await tapScrolled(tester, find.byKey(const Key('report-cancel')));
    expect(find.text(he.communityStepReview), findsOneWidget);
    await tapScrolled(tester, find.byKey(const Key('report-to-confirm')));
    expect(
      tester.widget<CheckboxListTile>(find.byKey(const Key('report-consent-box'))).value,
      isFalse,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(he.communityStepWrite), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byKey(const Key('report-text'))).controller!.text,
      message,
    );
  });

  testWidgets('a high-impact domain is held for review', (tester) async {
    await startCommunity(tester);
    await openReport(tester);
    await writeAndReview(
      tester,
      'נדרש עדכון פרטים באזור האישי לפני חסימת השירות: https://gov-services.example/update',
    );
    await tapScrolled(tester, find.byKey(const Key('report-to-confirm')));
    await tapScrolled(tester, find.byKey(const Key('report-consent-box')));
    await tapScrolled(tester, find.byKey(const Key('report-submit')));
    expect(find.text(he.communityHeldNote), findsOneWidget);
    expect(submitted(tester).single.record.status, ModerationStatus.held);
  });

  testWidgets('a repeat of a queued report is added and marked', (tester) async {
    await startCommunity(tester);
    await openReport(tester);
    await writeAndReview(
      tester,
      'דוח תנועה על סך 250 ש"ח טרם שולם. כדי להימנע מעיקול שלמו כאן: https://pay-fine.test/x',
    );
    await tapScrolled(tester, find.byKey(const Key('report-to-confirm')));
    await tapScrolled(tester, find.byKey(const Key('report-consent-box')));
    await tapScrolled(tester, find.byKey(const Key('report-submit')));
    expect(find.text(he.communityDuplicateNote), findsOneWidget);
    expect(submitted(tester).single.duplicates, isNotEmpty);
  });

  testWidgets('English: left to right, English placeholders, Hebrew text keeps its direction',
      (tester) async {
    await startCommunity(tester, language: 'en');
    expect(find.text(en.communityReportEntry), findsOneWidget);
    await openReport(tester);
    expect(Directionality.of(tester.element(find.text(en.communityStepWrite))), TextDirection.ltr);
    await writeAndReview(tester, message);
    final text = reviewText(tester);
    expect(text, contains(en.communityPlaceholderPersonName));
    expect(text, contains(en.communityPlaceholderIsraeliId));
    final field = tester.widget<TextField>(find.byKey(const Key('report-review-text')));
    expect(field.textDirection, TextDirection.rtl, reason: 'the message is Hebrew');
    await expectAccessible(tester);
  });

  testWidgets('200% text: every step lays out without overflow', (tester) async {
    await startCommunity(tester, textScale: 2);
    await openReport(tester);
    expect(tester.takeException(), isNull);
    await writeAndReview(tester, message);
    expect(tester.takeException(), isNull);
    await tapScrolled(tester, find.byKey(const Key('report-to-confirm')));
    expect(tester.takeException(), isNull);
    await tapScrolled(tester, find.byKey(const Key('report-consent-box')));
    await tapScrolled(tester, find.byKey(const Key('report-submit')));
    expect(tester.takeException(), isNull);
    expect(find.text(he.communitySubmittedTitle), findsOneWidget);
  });
}
