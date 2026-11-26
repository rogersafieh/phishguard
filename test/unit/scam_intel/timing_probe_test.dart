// Feature 006: records the SC-26-5 measurement on the DEVELOPMENT MACHINE (a
// desktop JIT test run). It is not a device measurement and is labelled so.
// It asserts only the target, so a regression is caught; the figure printed is
// what is recorded in the review packet.

import 'package:flutter_test/flutter_test.dart';

import 'support/timing.dart';

void main() {
  test('development-machine timing for 2,000 characters', () {
    final times = measureCheckMicros();
    // The measurement is the product of this test, so it is printed.
    // ignore: avoid_print
    print(summarise(times, 'development machine (Windows desktop, Dart JIT)'));
    expect(times[times.length ~/ 2] / 1000, lessThan(300));
  });
}
