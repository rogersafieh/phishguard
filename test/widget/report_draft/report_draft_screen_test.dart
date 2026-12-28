// Feature 017 (FR-35): the report draft screen (S12).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/report_draft/incident_content.dart';
import 'package:phishguard/features/report/share_warning.dart';
import 'package:phishguard/features/report_draft/report_draft_screen.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';

import '../../support/fake_screenshot.dart';
import '../../support/harness.dart';

final AppLocalizationsEn en = AppLocalizationsEn();
final DateTime today = DateTime(2026, 12, 28);

Future<void> pump(
  WidgetTester tester, {
  FakeShareOut? share,
  Locale locale = const Locale('he'),
  TextScaler textScaler = TextScaler.noScaling,
}) => pumpScreen(
  tester,
  const ReportDraftScreen(),
  locale: locale,
  textScaler: textScaler,
  overrides: <Override>[
    ...offlineSafeOverrides(),
    reportDraftClockProvider.overrideWithValue(() => today),
    if (share != null) shareOutProvider.overrideWithValue(share),
  ],
);

Future<void> type(WidgetTester tester, String key, String text) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.enterText(find.byKey(Key(key)), text);
}

Future<void> create(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('report-draft-create')));
  await tester.tap(find.byKey(const Key('report-draft-create')));
  await tester.pumpAndSettle();
}

String draftText(WidgetTester tester) => tester
    .widget<SelectableText>(find.byKey(const Key('report-draft-text')))
    .data!;

void main() {
  testWidgets(
    'starts with the form, the privacy notice and the date of today',
    (tester) async {
      await pump(tester);

      expect(find.byKey(const Key('report-draft-form')), findsOneWidget);
      expect(find.text(he.reportDraftIntro), findsOneWidget);
      expect(find.text(he.reportDraftNotStoredNotice), findsOneWidget);
      expect(find.text(he.reportDraftDateButton('28.12.2026')), findsOneWidget);
      expect(find.byKey(const Key('report-draft-preview')), findsNothing);
    },
  );

  testWidgets('an empty form still builds a valid draft', (tester) async {
    await pump(tester);
    await create(tester);

    expect(find.byKey(const Key('report-draft-preview')), findsOneWidget);
    final text = draftText(tester);
    expect(text, startsWith(kDraftTitle.he));
    expect(text, contains('תאריך האירוע: 28.12.2026'));
    expect(text, contains(kDraftNothingDone.he));
  });

  testWidgets('the form fills the draft in Hebrew', (tester) async {
    await pump(tester);

    await tester.ensureVisible(
      find.byKey(const Key('report-draft-channel-whatsapp')),
    );
    await tester.tap(find.byKey(const Key('report-draft-channel-whatsapp')));
    await tester.pump();
    await tester.ensureVisible(
      find.byKey(const Key('report-draft-action-clickedLink')),
    );
    await tester.tap(find.byKey(const Key('report-draft-action-clickedLink')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('report-draft-action-sentMoney')));
    await tester.pump();
    await type(tester, 'report-draft-amount', '350');
    await type(tester, 'report-draft-sender', '050-1234567');
    await type(tester, 'report-draft-link', 'https://post-il.example/x');
    await type(tester, 'report-draft-description', 'ביקשו תשלום קטן');
    await create(tester);

    final text = draftText(tester);
    expect(text, contains('איך יצרו קשר: הודעת WhatsApp'));
    expect(text, contains('• לחצתי על קישור'));
    expect(text, contains('• העברתי כסף'));
    expect(text, contains('סכום ששולם: 350 ₪'));
    expect(text, contains('050-1234567'));
    expect(text, contains('hxxps://post-il[.]example/x'));
    expect(text, contains('ביקשו תשלום קטן'));
    expect(find.text(he.reportDraftLinkNotice), findsOneWidget);
  });

  testWidgets('the English interface builds an English draft', (tester) async {
    await pump(tester, locale: const Locale('en'));
    await create(tester);

    final text = draftText(tester);
    expect(text, startsWith(kDraftTitle.en));
    expect(text, contains('Date of the incident: 28.12.2026'));
    expect(find.text(en.reportDraftCopyAction), findsOneWidget);
  });

  testWidgets('pasted agorot are preserved in the preview', (tester) async {
    await pump(tester);
    await type(tester, 'report-draft-amount', '9.90');
    await create(tester);
    expect(draftText(tester), contains('9.90 ₪'));
  });

  testWidgets('invalid amounts block preview until corrected', (tester) async {
    await pump(tester, locale: const Locale('en'));
    await type(tester, 'report-draft-amount', '12a-3.4');
    await create(tester);
    expect(find.text(en.reportDraftAmountError), findsOneWidget);
    expect(find.byKey(const Key('report-draft-preview')), findsNothing);
    await type(tester, 'report-draft-amount', '9,90');
    await create(tester);
    expect(draftText(tester), contains('9.90 ₪'));
  });

  testWidgets('a card number in the description is hidden in the draft', (
    tester,
  ) async {
    await pump(tester);
    await type(
      tester,
      'report-draft-description',
      'שילמתי עם 4580 1234 1234 1234',
    );
    await create(tester);

    final text = draftText(tester);
    expect(text, contains(kDraftCardRemoved.he));
    expect(text, isNot(contains('4580')));
    expect(find.text(he.reportDraftReviewNotice), findsOneWidget);
  });

  testWidgets('without a link there is no link notice', (tester) async {
    await pump(tester);
    await create(tester);

    expect(find.text(he.reportDraftLinkNotice), findsNothing);
  });

  testWidgets('"back to editing" keeps what was typed', (tester) async {
    await pump(tester);
    await type(tester, 'report-draft-sender', '03-5551234');
    await create(tester);

    await tester.ensureVisible(find.byKey(const Key('report-draft-edit')));
    await tester.tap(find.byKey(const Key('report-draft-edit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('report-draft-form')), findsOneWidget);
    final field = tester.widget<TextField>(
      find.byKey(const Key('report-draft-sender')),
    );
    expect(field.controller!.text, '03-5551234');
  });

  testWidgets('Copy puts the whole draft on the clipboard', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await pump(tester);
    await type(tester, 'report-draft-sender', '050-1234567');
    await create(tester);
    final shown = draftText(tester);

    await tester.ensureVisible(find.byKey(const Key('report-draft-copy')));
    await tester.tap(find.byKey(const Key('report-draft-copy')));
    await tester.pump();

    expect(copied, shown);
    expect(find.text(he.reportDraftCopied), findsOneWidget);
  });

  testWidgets('Share hands the same text to the share sheet', (tester) async {
    final share = FakeShareOut();
    await pump(tester, share: share);
    await type(tester, 'report-draft-sender', '050-1234567');
    await create(tester);
    final shown = draftText(tester);

    await tester.ensureVisible(find.byKey(const Key('report-draft-share')));
    await tester.tap(find.byKey(const Key('report-draft-share')));
    await tester.pumpAndSettle();

    expect(share.shared, <String>[shown]);
    expect(find.text(he.reportDraftShareFailed), findsNothing);
  });

  testWidgets('nothing is shared until the user taps Share', (tester) async {
    final share = FakeShareOut();
    await pump(tester, share: share);
    await create(tester);

    expect(share.shared, isEmpty);
  });

  testWidgets('if the share sheet cannot open, the user is told', (
    tester,
  ) async {
    final share = FakeShareOut(opens: false);
    await pump(tester, share: share);
    await create(tester);

    await tester.ensureVisible(find.byKey(const Key('report-draft-share')));
    await tester.tap(find.byKey(const Key('report-draft-share')));
    await tester.pumpAndSettle();

    expect(find.text(he.reportDraftShareFailed), findsOneWidget);
  });

  testWidgets('does not break at 200% text size, form or draft', (
    tester,
  ) async {
    await pump(tester, textScaler: const TextScaler.linear(2));
    expect(tester.takeException(), isNull);
    await type(tester, 'report-draft-description', 'ת' * 300);
    await create(tester);

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('report-draft-preview')), findsOneWidget);
  });

  testWidgets('Home has an entry that opens the report draft', (tester) async {
    final router = await pumpApp(tester, overrides: offlineSafeOverrides());

    await tester.ensureVisible(find.byKey(const Key('home-report-draft')));
    expect(find.text(he.homeReportDraftAction), findsOneWidget);
    await tester.tap(find.byKey(const Key('home-report-draft')));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/report-draft');
  });

  testWidgets('"who to report to" opens the help screen', (tester) async {
    final router = await pumpApp(
      tester,
      initialLocation: '/report-draft',
      overrides: offlineSafeOverrides(),
    );
    await create(tester);

    await tester.ensureVisible(find.byKey(const Key('report-draft-where')));
    await tester.tap(find.byKey(const Key('report-draft-where')));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/help');
  });
}
