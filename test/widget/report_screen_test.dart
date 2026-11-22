// T070: S03 presentation guarantees (FR-007, FR-005, SC-007).
//
// Four levels render as a Hebrew word plus an icon; no numeric probability
// appears anywhere; URLs are inert; and `unknown` offers "edit input and
// analyse again" rather than a retry.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';
import 'package:phishguard/features/report/report_controller.dart';
import 'package:phishguard/features/report/report_screen.dart';
import 'package:phishguard/features/report/risk_level_badge.dart';

import '../support/harness.dart';

void main() {
  Future<void> pumpReport(
    WidgetTester tester,
    RiskReport report, {
    String sessionText = 'ההודעה החשודה שנבדקה',
  }) async {
    await pumpScreen(
      tester,
      const ReportScreen(),
      overrides: reportOverrides(report, sessionText: sessionText),
    );
  }

  group('all four risk levels', () {
    final words = <RiskLevel, String>{
      RiskLevel.low: he.riskLevelLow,
      RiskLevel.medium: he.riskLevelMedium,
      RiskLevel.high: he.riskLevelHigh,
      RiskLevel.unknown: he.riskLevelUnknown,
    };

    for (final entry in words.entries) {
      testWidgets('${entry.key.name} renders a Hebrew word and an icon',
          (tester) async {
        await pumpReport(tester, buildReport(riskLevel: entry.key));

        expect(find.text(entry.value), findsOneWidget);
        // The icon is the non-colour channel: colour alone would fail NFR-08.
        expect(find.byIcon(riskLevelIcon(entry.key)), findsOneWidget);
      });

      testWidgets('${entry.key.name} is labelled for a screen reader',
          (tester) async {
        await pumpReport(tester, buildReport(riskLevel: entry.key));

        expect(
          find.bySemanticsLabel(
            RegExp(RegExp.escape(he.riskLevelSemanticsLabel(entry.value))),
          ),
          findsOneWidget,
        );
      });
    }

    test('each level has a distinct icon', () {
      final icons = RiskLevel.values.map(riskLevelIcon).toSet();
      expect(icons, hasLength(RiskLevel.values.length));
    });
  });

  testWidgets('renders reasons, actions and the no-guarantee notice',
      (tester) async {
    await pumpReport(
      tester,
      buildReport(
        reasons: const <RiskReason>[
          RiskReason(category: 'urgency', text: 'לחץ זמן חריג'),
        ],
        recommendedActions: const <String>['אל תלחצו על הקישור'],
      ),
    );

    expect(find.text(he.reportReasonsHeading), findsOneWidget);
    expect(find.text('לחץ זמן חריג'), findsOneWidget);
    expect(find.text(he.reportActionsHeading), findsOneWidget);
    expect(find.text('אל תלחצו על הקישור'), findsOneWidget);
    expect(find.text(he.reportNoGuaranteeNotice), findsOneWidget);
    expect(find.text(he.reportIndependentVerification), findsOneWidget);
  });

  testWidgets('bounds an over-long evidence snippet to 120 characters',
      (tester) async {
    // Defence in depth for FR-007's screenshot-safety guarantee: without the
    // client-side truncation, a buggy or hostile server could put the whole
    // pasted message in evidenceSnippet and have the default report view echo
    // it back. The contract caps it at 120 (data-model.md §1.5).
    const leak = 'סודי-דליפה';
    await pumpReport(
      tester,
      buildReport(
        reasons: <RiskReason>[
          RiskReason(
            category: 'urgency',
            text: 'דחיפות חריגה',
            evidenceSnippet: '$leak${'א' * 500}',
          ),
        ],
      ),
    );

    final rendered = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .firstWhere((value) => value.contains(leak));
    expect(rendered.length, lessThanOrEqualTo(120));
    expect(rendered.endsWith('…'), isTrue);
  });

  testWidgets('renders no numeric probability, percentage or score',
      (tester) async {
    // Constitution IV: there is no number to render, and no code path that
    // could introduce one — a payload carrying such a field is rejected
    // upstream of this screen (T062).
    await pumpReport(tester, buildReport());

    // A percentage, or a standalone decimal fraction such as 0.97. The word
    // boundary keeps the date stamp (20.11.2026) out of it. The structural
    // guarantee — that a payload carrying such a field never reaches this
    // screen at all — is covered by T062.
    final percent = RegExp(r'\d\s*%');
    final fraction = RegExp(r'\b0\.\d+');
    for (final text in tester.widgetList<Text>(find.byType(Text))) {
      final value = text.data;
      if (value == null) {
        continue;
      }
      expect(percent.hasMatch(value), isFalse, reason: value);
      expect(fraction.hasMatch(value), isFalse, reason: value);
    }
  });

  group('URL findings are inert (T058, FR-005, NFR-13)', () {
    final report = buildReport(
      urlFindings: const <UrlFinding>[
        UrlFinding(
          host: 'isr-post-delivery.co',
          flags: <String>['look_alike_domain'],
          limits: <String>['shortened; destination unknown'],
        ),
      ],
    );

    testWidgets('renders the host, its flags and its limits', (tester) async {
      await pumpReport(tester, report);

      expect(find.text(he.reportUrlFindingsHeading), findsOneWidget);
      expect(
        find.textContaining('isr-post-delivery.co'),
        findsOneWidget,
      );
      expect(
        find.textContaining('look_alike_domain'),
        findsOneWidget,
      );
      expect(find.text(he.reportUrlNotClickableNotice), findsOneWidget);
    });

    testWidgets('wraps the host in a bidi isolate', (tester) async {
      await pumpReport(tester, report);

      final hostText = tester
          .widgetList<Text>(find.byType(Text))
          .firstWhere((t) => (t.data ?? '').contains('isr-post-delivery.co'));
      // U+2068 FSI … U+2069 PDI keeps the label order intact inside RTL.
      expect(hostText.data!.codeUnitAt(0), 0x2068);
      expect(hostText.data!.codeUnits.last, 0x2069);
    });

    testWidgets('no text span carries a tap recognizer', (tester) async {
      await pumpReport(tester, report);

      for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
        rich.text.visitChildren((span) {
          if (span is TextSpan) {
            expect(
              span.recognizer,
              isNull,
              reason: 'a URL must never be tappable: ${span.text}',
            );
          }
          return true;
        });
      }
    });

    testWidgets('the host is not inside any tappable widget', (tester) async {
      await pumpReport(tester, report);

      final hostFinder = find.textContaining('isr-post-delivery.co');
      expect(
        find.ancestor(of: hostFinder, matching: find.byType(InkWell)),
        findsNothing,
      );
      expect(
        find.ancestor(of: hostFinder, matching: find.byType(GestureDetector)),
        findsNothing,
      );
      expect(
        find.ancestor(of: hostFinder, matching: find.byType(TextButton)),
        findsNothing,
      );
    });
  });

  group('unknown vs failure actions (FR-007, FR-010)', () {
    testWidgets('unknown offers edit-and-reanalyse, never retry',
        (tester) async {
      await pumpReport(tester, buildReport(riskLevel: RiskLevel.unknown));

      expect(find.text(he.reportEditAndReanalyzeAction), findsOneWidget);
      expect(find.text(he.failureRetryAction), findsNothing);
    });

    for (final level in <RiskLevel>[
      RiskLevel.low,
      RiskLevel.medium,
      RiskLevel.high,
    ]) {
      testWidgets('${level.name} offers neither retry nor reanalyse',
          (tester) async {
        await pumpReport(tester, buildReport(riskLevel: level));

        expect(find.text(he.failureRetryAction), findsNothing);
        expect(find.text(he.reportEditAndReanalyzeAction), findsNothing);
      });
    }

    testWidgets('a failure shows retry and edit but no risk level',
        (tester) async {
      await pumpScreen(
        tester,
        const ReportScreen(),
        overrides:
            reportStateOverrides(const ReportFailure(SchemaInvalidError())),
      );

      expect(find.text(he.failureTitle), findsWidgets);
      expect(find.text(he.failureSchemaInvalid), findsOneWidget);
      expect(find.text(he.failureRetryAction), findsOneWidget);
      expect(find.text(he.failureEditAction), findsOneWidget);
      expect(find.text(he.failureNoRiskLevelNotice), findsOneWidget);

      // No verdict of any kind for a failed attempt.
      for (final word in <String>[
        he.riskLevelLow,
        he.riskLevelMedium,
        he.riskLevelHigh,
        he.riskLevelUnknown,
      ]) {
        expect(find.text(word), findsNothing, reason: word);
      }
    });

    testWidgets('a rate-limit failure states the wait in whole minutes',
        (tester) async {
      // FR-014: round up, so the user is never told to wait "0 minutes".
      await pumpScreen(
        tester,
        const ReportScreen(),
        overrides: reportStateOverrides(
          const ReportFailure(
            RateLimitedError(retryAfter: Duration(seconds: 61)),
          ),
        ),
      );

      expect(find.text(he.failureRateLimitedWithWait(2)), findsOneWidget);
    });

    testWidgets('cancellation is honest that the abort is best-effort',
        (tester) async {
      await pumpScreen(
        tester,
        const ReportScreen(),
        overrides: reportStateOverrides(const ReportCancelled()),
      );

      expect(find.text(he.cancelledTitle), findsOneWidget);
      expect(find.text(he.cancelledBody), findsOneWidget);
      // FR-009 forbids claiming the upstream call was guaranteed to stop.
      expect(he.cancelledBody, contains('איננו יכולים להבטיח'));
    });
  });

  group('the pasted text is not echoed by default (FR-007)', () {
    const sessionText = 'סודי: קוד האימות שלי הוא 998877 ואל תספרו לאף אחד';

    testWidgets('the default view does not contain the pasted text',
        (tester) async {
      await pumpReport(
        tester,
        buildReport(),
        sessionText: sessionText,
      );

      expect(find.textContaining('998877'), findsNothing);
      expect(find.textContaining(sessionText), findsNothing);
    });

    testWidgets('the view-text affordance reveals it on demand',
        (tester) async {
      await pumpReport(
        tester,
        buildReport(),
        sessionText: sessionText,
      );

      await tapScrolled(tester, find.text(he.reportViewTextAction));

      expect(find.text(sessionText), findsOneWidget);
      expect(find.text(he.reportViewTextNotice), findsOneWidget);
    });
  });

  testWidgets('the language-scope limitation is lifted next to the badge '
      '(T111)', (tester) async {
    await pumpReport(
      tester,
      buildReport(
        riskLevel: RiskLevel.unknown,
        limitations: <String>[he.reportLanguageScopeLimitation],
      ),
    );

    // Shown exactly once, prominently, and not duplicated in the list.
    expect(find.text(he.reportLanguageScopeLimitation), findsOneWidget);
    expect(find.text(he.reportLimitationsHeading), findsNothing);
  });

  testWidgets('other limitations keep their own section', (tester) async {
    await pumpReport(
      tester,
      buildReport(limitations: const <String>['הבדיקה אינה בודקת קבצים']),
    );

    expect(find.text(he.reportLimitationsHeading), findsOneWidget);
    expect(find.text('הבדיקה אינה בודקת קבצים'), findsOneWidget);
  });

  testWidgets('shows the in-flight progress state with a cancel action',
      (tester) async {
    // settle: false — the progress indicator animates forever, so settling
    // would never return.
    await pumpScreen(
      tester,
      const ReportScreen(),
      overrides: reportStateOverrides(const ReportProgress()),
      settle: false,
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(he.analysisProgressTitle), findsOneWidget);
    expect(find.text(he.analysisCancelAction), findsOneWidget);
  });
}
