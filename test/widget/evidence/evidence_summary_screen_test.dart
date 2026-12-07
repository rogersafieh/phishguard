// T709: S03b "What the checks found". Contract invariants 1 to 4 and 6 in
// both languages, both entry points, inert hosts, 200% text.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart';
import 'package:phishguard/domain/urlcheck/url_check_service.dart';
import 'package:phishguard/features/evidence/evidence_summary_screen.dart';
import 'package:phishguard/features/input/input_controller.dart';
import 'package:phishguard/features/report/risk_level_badge.dart';

import '../../support/harness.dart';
import 'evidence_support.dart';

void main() {
  for (final lang in <String>['he', 'en']) {
    final l10n = l10nFor(lang);

    group('[$lang] opened from the AI report', () {
      testWidgets('one section per check, the level only in the AI section', (
        tester,
      ) async {
        final rig = await launchEvidence(tester, lang: lang);
        await rig.runAi(kMessage);
        rig.router.go('/report');
        await tester.pumpAndSettle();

        await tapScrolled(tester, find.byKey(const Key('evidence-open')));

        // Invariant 6: the title is not "report".
        final title = tester.widget<Text>(
          find.descendant(of: find.byType(AppBar), matching: find.byType(Text)),
        );
        expect(title.data, l10n.evidenceTitle);
        expect(title.data, isNot(contains('דוח')));
        expect(title.data!.toLowerCase(), isNot(contains('report')));

        // Both sections, AI first.
        final aiCard = find.byKey(
          const ValueKey('evidence-section-aiAnalysis'),
        );
        final linkCard = find.byKey(
          const ValueKey('evidence-section-linkStructure'),
        );
        expect(aiCard, findsOneWidget);
        expect(linkCard, findsOneWidget);
        expect(
          tester.getTopLeft(aiCard).dy,
          lessThan(tester.getTopLeft(linkCard).dy),
        );

        // Invariant 1: one level, inside the AI section, nowhere else.
        expect(find.byType(RiskLevelBadge), findsOneWidget);
        expect(
          inSection('aiAnalysis', find.byType(RiskLevelBadge)),
          findsOneWidget,
        );
        expect(find.text(l10n.evidenceAiLevelNote), findsOneWidget);

        // Invariant 2: statuses as words, in the overview and the cards.
        expect(
          find.byKey(const ValueKey('evidence-status-aiAnalysis')),
          findsOneWidget,
        );
        expect(
          inSection('aiAnalysis', find.text(l10n.evidenceStatusDone)),
          findsOneWidget,
        );
        expect(
          inSection(
            'linkStructure',
            find.text(l10n.evidenceStatusNotPerformed),
          ),
          findsOneWidget,
        );
        expect(
          inSection('aiAnalysis', find.text(l10n.evidenceClassAi)),
          findsWidgets,
        );

        // Invariant 3: scope and provenance on the completed section.
        expect(
          inSection('aiAnalysis', find.text(l10n.evidenceScopeAi)),
          findsOneWidget,
        );
        expect(
          inSection('aiAnalysis', find.text(l10n.evidenceProvenanceHeading)),
          findsOneWidget,
        );
        expect(
          inSection('aiAnalysis', find.textContaining('claude-haiku-5-5')),
          findsOneWidget,
        );

        // The missing check is offered, and opening the summary sent
        // nothing to it.
        expect(
          find.byKey(const ValueKey('evidence-run-linkStructure')),
          findsOneWidget,
        );
        expect(rig.link.sentBodies, isEmpty);
        expect(rig.ai.sentBodies, hasLength(1));

        // Invariant 7: verification first, every step with its basis.
        final first = find.byKey(const ValueKey('evidence-recommendation-0'));
        expect(
          find.descendant(
            of: first,
            matching: find.text(l10n.evidenceRecVerify),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: first,
            matching: find.text(
              l10n.evidenceBasisLabel(l10n.evidenceBasisAlways),
            ),
          ),
          findsOneWidget,
        );
        expect(find.text(l10n.evidenceNoneOfTheChecks), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });

    group('[$lang] opened from the link findings', () {
      testWidgets('the link evidence is classified; no level anywhere', (
        tester,
      ) async {
        final rig = await launchEvidence(tester, lang: lang);
        await rig.runLink(kAddress);
        rig.router.go('/link/result');
        await tester.pumpAndSettle();

        await tapScrolled(tester, find.byKey(const Key('evidence-open')));

        expect(find.byType(RiskLevelBadge), findsNothing);
        expect(
          inSection('linkStructure', find.text(l10n.evidenceStatusDone)),
          findsOneWidget,
        );
        expect(
          inSection('aiAnalysis', find.text(l10n.evidenceStatusNotPerformed)),
          findsOneWidget,
        );
        for (final word in <String>[
          l10n.evidenceClassObservation,
          l10n.evidenceClassIndicator,
          l10n.evidenceClassLimitation,
        ]) {
          expect(inSection('linkStructure', find.text(word)), findsWidgets);
        }
        expect(
          inSection('linkStructure', find.text(l10n.evidenceSentLinkText)),
          findsOneWidget,
        );
        expect(
          inSection('linkStructure', find.textContaining('url-engine-m1')),
          findsOneWidget,
        );
        expect(rig.ai.sentBodies, isEmpty);
      });

      testWidgets('hosts are inert, isolated text: nothing tappable', (
        tester,
      ) async {
        final rig = await launchEvidence(tester, lang: lang);
        final id = await rig.runLink(kAddress);
        await rig.openSummary(
          tester,
          EvidenceOpening(
            subject: kAddress,
            linkRequestId: id,
            linkSentWholeText: true,
          ),
        );

        final domain = find.text('\u2068evil.ru\u2069');
        expect(domain, findsOneWidget, reason: 'FSI…PDI isolated');
        expect(
          find.ancestor(of: domain, matching: find.byType(InkWell)),
          findsNothing,
        );
        expect(
          find.ancestor(of: domain, matching: find.byType(GestureDetector)),
          findsNothing,
        );
        for (final paragraph in tester.widgetList<RichText>(
          find.byType(RichText),
        )) {
          paragraph.text.visitChildren((span) {
            if (span is TextSpan) {
              expect(span.recognizer, isNull);
            }
            return true;
          });
          final root = paragraph.text;
          if (root is TextSpan) {
            expect(root.recognizer, isNull);
          }
        }
      });
    });

    testWidgets(
      '[$lang] a text without an address: link check not applicable',
      (tester) async {
        final rig = await launchEvidence(tester, lang: lang);
        const text = 'התקשרו אלינו מיד למספר שבהודעה כדי לשחרר את החבילה';
        final id = await rig.runAi(text);
        await rig.openSummary(
          tester,
          EvidenceOpening(subject: text, aiRequestId: id),
        );
        expect(
          inSection(
            'linkStructure',
            find.text(l10n.evidenceStatusNotApplicable),
          ),
          findsOneWidget,
        );
        expect(
          inSection('linkStructure', find.text(l10n.evidenceLinkNoAddress)),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('evidence-run-linkStructure')),
          findsNothing,
        );
      },
    );

    testWidgets('[$lang] a result for another text never appears', (
      tester,
    ) async {
      final rig = await launchEvidence(tester, lang: lang);
      await rig.runAi('טקסט אחר לגמרי');
      // Opened for kMessage with a request id that is not the service's.
      await rig.openSummary(
        tester,
        const EvidenceOpening(subject: kMessage, aiRequestId: 'not-this-one'),
      );
      expect(find.byType(RiskLevelBadge), findsNothing);
      expect(
        inSection('aiAnalysis', find.text(l10n.evidenceStatusNotPerformed)),
        findsOneWidget,
      );
    });
  }

  testWidgets('200% text on a phone: no overflow, every part reachable', (
    tester,
  ) async {
    final rig = await launchEvidence(
      tester,
      textScaler: const TextScaler.linear(2),
      surface: const Size(412, 915),
    );
    await rig.runAi(kMessage);
    await rig.runLink(kAddress);
    final aiId = rig.container.read(analysisServiceProvider).requestId;
    final linkId = rig.container.read(urlCheckServiceProvider).requestId;
    await rig.openSummary(
      tester,
      EvidenceOpening(
        subject: kMessage,
        aiRequestId: aiId,
        linkRequestId: linkId,
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.byKey(const Key('evidence-home')),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
    // No paragraph is clipped by its box.
    for (final element in find.byType(RichText).evaluate()) {
      final render = element.renderObject! as RenderParagraph;
      expect(
        render.didExceedMaxLines,
        isFalse,
        reason: 'clipped: "${render.text.toPlainText()}"',
      );
    }
  });

  testWidgets('opened without a text: an empty state, not a blank screen', (
    tester,
  ) async {
    final rig = await launchEvidence(tester);
    rig.router.go('/evidence');
    await tester.pumpAndSettle();
    expect(find.text(he.evidenceAbsentBody), findsOneWidget);
    expect(find.byKey(const Key('evidence-home')), findsOneWidget);
  });

  testWidgets('"Back to home" clears both checks and the input', (
    tester,
  ) async {
    final rig = await launchEvidence(tester);
    final aiId = await rig.runAi(kMessage);
    final linkId = await rig.runLink(kAddress);
    await rig.openSummary(
      tester,
      EvidenceOpening(
        subject: kMessage,
        aiRequestId: aiId,
        linkRequestId: linkId,
      ),
    );
    await tapScrolled(tester, find.byKey(const Key('evidence-home')));
    expect(currentPath(rig.router), '/home');
    expect(rig.container.read(analysisServiceProvider).requestId, isEmpty);
    expect(rig.container.read(urlCheckServiceProvider).requestId, isNull);
    expect(rig.container.read(urlCheckServiceProvider).text, isNull);
    expect(rig.container.read(inputControllerProvider).text, isEmpty);
  });

  testWidgets('"I already responded" opens the post-exposure guidance', (
    tester,
  ) async {
    final rig = await launchEvidence(tester);
    final aiId = await rig.runAi(kMessage);
    await rig.openSummary(
      tester,
      EvidenceOpening(subject: kMessage, aiRequestId: aiId),
    );
    await tapScrolled(
      tester,
      find.byKey(const Key('evidence-already-responded')),
    );
    expect(find.byType(BottomSheet), findsOneWidget);
  });
}
