// Feature 006 (SC-26-5): times the on-device check for a 2,000-character
// message. Run with `flutter test integration_test/scam_intel_timing_test.dart
// -d <device>` and pass the truth about the device with
// `--dart-define=TIMING_WHERE="<label>"`. The engine is not wired to any UI;
// this only measures it. Synthetic pack only.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/unit/scam_intel/support/timing.dart';

const String where = String.fromEnvironment(
  'TIMING_WHERE',
  defaultValue: 'UNLABELLED',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('scam-intel check time for 2,000 characters', (tester) async {
    final times = measureCheckMicros();
    // The measurement is the product of this test, so it is printed.
    // ignore: avoid_print
    print(summarise(times, where));
    expect(times, isNotEmpty);
  });
}
