// Feature 006: the SC-26-5 timing measurement, shared by the desktop test and
// the emulator or device integration test. It only measures; the label that
// says WHERE it ran (development machine, emulator, physical device) is
// supplied by the caller and must be honest.

import 'fixtures.dart';

/// Runs the 2,000-character check [runs] times against a synthetic pack of
/// [ruleCount] rules and returns the per-check times in microseconds, sorted.
List<int> measureCheckMicros({int runs = 200, int ruleCount = 200}) {
  final rules = [
    for (var i = 0; i < ruleCount; i++)
      rule(
        'r$i',
        all: [
          host('h$i.synthetic.example'),
          phrase('unlikely phrase number $i xx'),
        ],
      ),
    rule(
      'b-pattern',
      tier: 'B',
      campaign: null,
      languages: ['he', 'en'],
      all: [lex('pay_demand'), structural('has_link')],
      distinguishing: 'synthetic',
    ),
    // Round 15: a clause-scoped rule, so the timing covers the clause path.
    rule(
      'b-clause',
      tier: 'B',
      campaign: null,
      languages: ['he', 'en'],
      all: [
        clause('pay_demand', ['pay_demand_ar']),
      ],
      distinguishing: 'synthetic',
    ),
  ];
  final engine = engineFor(defaultPack(rules: rules));
  final text = List.generate(
    400,
    (i) =>
        'word$i ${i % 9 == 0 ? heWordPayment : 'abc'} https://h$i.example.invalid/x',
  ).join(' ').substring(0, 2000);
  // Warm up: the first runs include one-time costs (JIT, regex compilation).
  for (var i = 0; i < 20; i++) {
    engine.check(text);
  }
  final times = <int>[];
  final sw = Stopwatch();
  for (var i = 0; i < runs; i++) {
    sw
      ..reset()
      ..start();
    engine.check(text);
    sw.stop();
    times.add(sw.elapsedMicroseconds);
  }
  return times..sort();
}

/// A one-line summary, in milliseconds.
String summarise(List<int> sorted, String where) {
  double ms(int i) => sorted[i] / 1000;
  final n = sorted.length;
  return 'TIMING where="$where" runs=$n '
      'median=${ms(n ~/ 2).toStringAsFixed(2)}ms '
      'p95=${ms((n * 95) ~/ 100).toStringAsFixed(2)}ms '
      'max=${ms(n - 1).toStringAsFixed(2)}ms target=300ms';
}
