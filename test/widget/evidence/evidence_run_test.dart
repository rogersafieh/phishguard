// T713, T717: running a missing check from the summary, each with its own
// consent (FR-27-06, FR-27-07), and the honest failure states (FR-27-09).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/urlcheck/url_check_api.dart'
    show kMaxLinkCheckTextLength;
import 'package:phishguard/domain/analysis/analysis_service.dart';
import 'package:phishguard/domain/urlcheck/url_check_service.dart';
import 'package:phishguard/features/evidence/evidence_summary_screen.dart';
import 'package:phishguard/features/evidence/link_run_consent_screen.dart';
import 'package:phishguard/features/input/input_controller.dart';
import 'package:phishguard/features/report/risk_level_badge.dart';

import '../../support/harness.dart';
import 'evidence_support.dart';

Future<EvidenceRig> openFromAi(
  WidgetTester tester, {
  String lang = 'he',
}) async {
  final rig = await launchEvidence(tester, lang: lang);
  final id = await rig.runAi(kMessage);
  await rig.openSummary(
    tester,
    EvidenceOpening(subject: kMessage, aiRequestId: id),
  );
  return rig;
}

Future<EvidenceRig> openFromLink(
  WidgetTester tester, {
  String lang = 'he',
  FakeAnalysisApi? ai,
  bool online = true,
}) async {
  final rig = await launchEvidence(tester, lang: lang, ai: ai, online: online);
  final id = await rig.runLink(kMessage);
  await rig.openSummary(
    tester,
    EvidenceOpening(
      subject: kMessage,
      linkRequestId: id,
      linkSentWholeText: true,
    ),
  );
  return rig;
}

void main() {
  for (final lang in <String>['he', 'en']) {
    final l10n = l10nFor(lang);

    group('[$lang] the link run', () {
      testWidgets('shows only the addresses; cancel sends nothing', (
        tester,
      ) async {
        final rig = await openFromAi(tester, lang: lang);
        await tapScrolled(
          tester,
          find.byKey(const ValueKey('evidence-run-linkStructure')),
        );

        expect(find.text(l10n.linkRunTitle), findsOneWidget);
        expect(find.text(l10n.linkRunIntro), findsOneWidget);
        expect(find.text('\u2068$kAddress\u2069'), findsOneWidget);
        // The wording of the message is not on this screen.
        expect(find.textContaining('החשבון ננעל'), findsNothing);
        expect(find.text(l10n.linkConsentTokenWarning), findsOneWidget);
        expect(rig.link.sentBodies, isEmpty, reason: 'nothing before confirm');

        await tapScrolled(tester, find.byKey(const Key('link-run-cancel')));
        expect(rig.link.sentBodies, isEmpty);
        expect(
          inSection(
            'linkStructure',
            find.text(l10n.evidenceStatusNotPerformed),
          ),
          findsOneWidget,
        );
      });

      testWidgets('confirm sends exactly the addresses; the section fills in', (
        tester,
      ) async {
        final rig = await openFromAi(tester, lang: lang);
        await tapScrolled(
          tester,
          find.byKey(const ValueKey('evidence-run-linkStructure')),
        );
        await tapScrolled(tester, find.byKey(const Key('link-run-confirm')));

        expect(rig.link.sentTexts, <String>[kAddress]);
        expect(
          inSection('linkStructure', find.text(l10n.evidenceStatusDone)),
          findsOneWidget,
        );
        expect(
          inSection('linkStructure', find.text(l10n.evidenceSentAddresses(1))),
          findsOneWidget,
        );
        // The AI section is unchanged and still the only one with a level.
        expect(find.byType(RiskLevelBadge), findsOneWidget);
        expect(rig.ai.sentBodies, hasLength(1));
      });

      testWidgets('the AI run goes through the consent step and returns', (
        tester,
      ) async {
        final rig = await openFromLink(tester, lang: lang);
        await tapScrolled(
          tester,
          find.byKey(const ValueKey('evidence-run-aiAnalysis')),
        );

        expect(find.text(l10n.consentTitle), findsOneWidget);
        expect(rig.ai.sentBodies, isEmpty, reason: 'nothing before confirm');

        await tapScrolled(tester, find.text(l10n.consentConfirmAction));

        expect(currentPath(rig.router), '/evidence');
        expect(rig.ai.sentTexts, <String>[kMessage]);
        expect(
          inSection('aiAnalysis', find.text(l10n.evidenceStatusDone)),
          findsOneWidget,
        );
        expect(
          inSection('aiAnalysis', find.byType(RiskLevelBadge)),
          findsOneWidget,
        );
        expect(find.text(l10n.evidenceAiEditedNote), findsNothing);
      });

      testWidgets('an edited text is analysed, and the section says so', (
        tester,
      ) async {
        final rig = await openFromLink(tester, lang: lang);
        await tapScrolled(
          tester,
          find.byKey(const ValueKey('evidence-run-aiAnalysis')),
        );
        await tester.enterText(find.byType(TextField), 'גרסה ערוכה של ההודעה');
        await tester.pumpAndSettle();
        await tapScrolled(tester, find.text(l10n.consentConfirmAction));

        expect(rig.ai.sentTexts, <String>['גרסה ערוכה של ההודעה']);
        expect(find.text(l10n.evidenceAiEditedNote), findsOneWidget);
      });

      testWidgets('cancelling the consent step sends nothing', (tester) async {
        final rig = await openFromLink(tester, lang: lang);
        await tapScrolled(
          tester,
          find.byKey(const ValueKey('evidence-run-aiAnalysis')),
        );
        await tapScrolled(tester, find.text(l10n.consentCancelAction));
        expect(currentPath(rig.router), '/evidence');
        expect(rig.ai.sentBodies, isEmpty);
        expect(
          inSection('aiAnalysis', find.text(l10n.evidenceStatusNotPerformed)),
          findsOneWidget,
        );
      });

      testWidgets('offline: no run button, the reason instead', (tester) async {
        final rig = await openFromLink(tester, lang: lang, online: false);
        expect(
          find.byKey(const ValueKey('evidence-run-aiAnalysis')),
          findsNothing,
        );
        expect(
          inSection('aiAnalysis', find.text(l10n.evidenceRunOffline)),
          findsOneWidget,
        );
        expect(rig.ai.sentBodies, isEmpty);
      });

      testWidgets('AI not configured: unavailable, no level, no retry', (
        tester,
      ) async {
        await openFromLink(
          tester,
          lang: lang,
          ai: FakeAnalysisApi(error: const NotConfiguredError()),
        );
        await tapScrolled(
          tester,
          find.byKey(const ValueKey('evidence-run-aiAnalysis')),
        );
        await tapScrolled(tester, find.text(l10n.consentConfirmAction));

        expect(
          inSection('aiAnalysis', find.text(l10n.evidenceStatusUnavailable)),
          findsOneWidget,
        );
        expect(
          inSection('aiAnalysis', find.text(l10n.evidenceAiNotConfigured)),
          findsOneWidget,
        );
        expect(find.byType(RiskLevelBadge), findsNothing);
        expect(
          find.byKey(const ValueKey('evidence-run-aiAnalysis')),
          findsNothing,
        );
        // The link section is untouched by the AI failure.
        expect(
          inSection('linkStructure', find.text(l10n.evidenceStatusDone)),
          findsOneWidget,
        );
      });

      testWidgets('a network failure offers a retry that asks again', (
        tester,
      ) async {
        final api = FakeAnalysisApi(error: const NetworkError());
        final rig = await openFromLink(tester, lang: lang, ai: api);
        await tapScrolled(
          tester,
          find.byKey(const ValueKey('evidence-run-aiAnalysis')),
        );
        await tapScrolled(tester, find.text(l10n.consentConfirmAction));
        expect(
          inSection('aiAnalysis', find.text(l10n.failureNetwork)),
          findsOneWidget,
        );
        expect(find.text(l10n.evidenceRetry), findsOneWidget);

        api.error = null;
        await tapScrolled(
          tester,
          find.byKey(const ValueKey('evidence-run-aiAnalysis')),
        );
        // The retry is a new consent, not a silent resend.
        expect(find.text(l10n.consentTitle), findsOneWidget);
        expect(rig.ai.sentBodies, hasLength(1));
        await tapScrolled(tester, find.text(l10n.consentConfirmAction));
        expect(rig.ai.sentBodies, hasLength(2));
        expect(
          inSection('aiAnalysis', find.text(l10n.evidenceStatusDone)),
          findsOneWidget,
        );
      });
    });
  }

  testWidgets(
    'from a failed AI report (no AI key): the link check still runs',
    (tester) async {
      final rig = await launchEvidence(
        tester,
        ai: FakeAnalysisApi(error: const NotConfiguredError()),
      );
      await rig.runAi(kMessage);
      rig.router.go('/report');
      await tester.pumpAndSettle();
      expect(find.text(he.failureTitle), findsWidgets);

      await tapScrolled(tester, find.byKey(const Key('evidence-open')));
      expect(
        inSection('aiAnalysis', find.text(he.evidenceAiNotConfigured)),
        findsOneWidget,
      );
      expect(find.byType(RiskLevelBadge), findsNothing);
      expect(rig.link.sentBodies, isEmpty);

      await tapScrolled(
        tester,
        find.byKey(const ValueKey('evidence-run-linkStructure')),
      );
      await tapScrolled(tester, find.byKey(const Key('link-run-confirm')));
      expect(rig.link.sentTexts, <String>[kAddress]);
      expect(
        inSection('linkStructure', find.text(he.evidenceStatusDone)),
        findsOneWidget,
      );
      expect(find.byType(RiskLevelBadge), findsNothing);
    },
  );

  testWidgets('leaving the summary releases a run it started', (tester) async {
    final rig = await openFromAi(tester);
    await tapScrolled(
      tester,
      find.byKey(const ValueKey('evidence-run-linkStructure')),
    );
    await tapScrolled(tester, find.byKey(const Key('link-run-confirm')));
    expect(rig.container.read(urlCheckServiceProvider).text, kAddress);

    rig.router.pop();
    await tester.pumpAndSettle();
    expect(rig.container.read(urlCheckServiceProvider).text, isNull);
  });

  testWidgets('an AI run started from the link findings is released on back', (
    tester,
  ) async {
    final rig = await openFromLink(tester);
    rig.container
        .read(inputControllerProvider.notifier)
        .onTextChanged('טיוטה של זרימה אחרת');
    await tapScrolled(
      tester,
      find.byKey(const ValueKey('evidence-run-aiAnalysis')),
    );
    await tapScrolled(tester, find.text(he.consentConfirmAction));
    expect(rig.ai.sentTexts, <String>[kMessage]);

    rig.router.pop();
    await tester.pumpAndSettle();
    expect(rig.container.read(analysisServiceProvider).requestId, isEmpty);
    expect(
      rig.container.read(inputControllerProvider).text,
      'טיוטה של זרימה אחרת',
    );
    // The link findings underneath are untouched.
    expect(rig.container.read(urlCheckServiceProvider).text, kMessage);
  });

  testWidgets(
    'a retry from a failed report is kept for the report underneath',
    (tester) async {
      final api = FakeAnalysisApi(error: const NetworkError());
      final rig = await launchEvidence(tester, ai: api);
      await rig.runAi(kMessage);
      rig.router.go('/report');
      await tester.pumpAndSettle();
      await tapScrolled(tester, find.byKey(const Key('evidence-open')));

      api.error = null;
      await tapScrolled(
        tester,
        find.byKey(const ValueKey('evidence-run-aiAnalysis')),
      );
      await tapScrolled(tester, find.text(he.consentConfirmAction));
      expect(find.byType(RiskLevelBadge), findsOneWidget);

      rig.router.pop();
      await tester.pumpAndSettle();
      // Back on the report, which now shows the retry's result.
      expect(currentPath(rig.router), '/report');
      expect(find.byType(RiskLevelBadge), findsOneWidget);
    },
  );

  testWidgets('the default consent step still opens the report', (
    tester,
  ) async {
    final rig = await launchEvidence(tester);
    rig.router.go('/input');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), kMessage);
    await tester.pumpAndSettle();
    rig.router.go('/consent');
    await tester.pumpAndSettle();
    await tapScrolled(tester, find.text(he.consentConfirmAction));
    expect(currentPath(rig.router), '/report');
  });

  group('the link run payload (research R3)', () {
    test('only http(s) addresses, one per line, in order', () {
      final p = LinkRunPayload.forText(
        'a https://one.example/x then http://two.example and ftp://no.example',
      );
      expect(p.text, 'https://one.example/x\nhttp://two.example');
      expect(p.omitted, 0);
    });

    test('addresses past the length limit are counted, not sent', () {
      final long = List<String>.generate(
        40,
        (i) => 'https://host$i.example/${'p' * 60}',
      ).join(' ');
      final p = LinkRunPayload.forText(long);
      expect(p.text.length, lessThanOrEqualTo(kMaxLinkCheckTextLength));
      expect(p.omitted, greaterThan(0));
      expect(p.addresses.length + p.omitted, 40);
    });

    test('no address, nothing to send', () {
      expect(LinkRunPayload.forText('no links here').addresses, isEmpty);
    });
  });
}
