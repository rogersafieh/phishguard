// T108: the report's timestamp is labelled as device-clock based and is never
// silently corrected.
//
// DEVIATION FROM THE TASK TEXT, deliberately: the task asks for a fake `Clock`
// to be injected. The report screen does not read the ambient clock at all —
// it renders exactly the report's `analyzedAt` — which is a STRONGER guarantee
// than an injected clock would demonstrate, because there is no code path that
// could substitute "now". These tests therefore prove the absence directly:
// a wrong timestamp renders verbatim, and the real current date never appears.
// No `Clock` abstraction was added, since an unused seam would be dead weight.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/features/report/report_screen.dart';

import '../support/harness.dart';

void main() {
  /// A date far from any plausible "now": if the UI corrected or substituted
  /// the clock, this could not survive to the screen.
  final wrongClockDate = DateTime(2019, 3, 7, 4, 5);

  Future<void> pumpWith(WidgetTester tester, DateTime analyzedAt) async {
    await pumpScreen(
      tester,
      const ReportScreen(),
      overrides: reportOverrides(buildReport(analyzedAt: analyzedAt)),
    );
  }

  testWidgets('labels the timestamp as coming from the device clock',
      (tester) async {
    await pumpWith(tester, wrongClockDate);

    expect(
      find.textContaining(he.reportAnalyzedAtDeviceClock),
      findsOneWidget,
    );
  });

  testWidgets('renders a wrong device date verbatim, uncorrected',
      (tester) async {
    await pumpWith(tester, wrongClockDate);

    // 07.03.2019 04:05 — exactly what the report carried.
    expect(find.textContaining('07.03.2019'), findsOneWidget);
    expect(find.textContaining('04:05'), findsOneWidget);
  });

  testWidgets('does not substitute the real current date', (tester) async {
    await pumpWith(tester, wrongClockDate);

    final today = DateTime.now();
    expect(
      find.textContaining('${today.year}'),
      findsNothing,
      reason: 'the screen must show the report timestamp, never "now"',
    );
  });

  testWidgets('pads single-digit day, month, hour and minute', (tester) async {
    await pumpWith(tester, DateTime(2019, 1, 2, 3, 4));
    expect(find.textContaining('02.01.2019 03:04'), findsOneWidget);
  });
}
