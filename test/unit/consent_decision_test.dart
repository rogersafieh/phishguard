// T114: ConsentDecision freshness + single-use consent latch
// (Constitution II — consent per upload; M2 — no requestId/consent reuse).

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/analysis/consent_decision.dart';

void main() {
  // RFC 4122 v4: 8-4-4-4-12 hex, version nibble 4, variant nibble 8/9/a/b.
  final uuidV4 = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  group('ConsentDecision.create', () {
    test('mints a fresh UUIDv4 requestId on every call', () {
      final a = ConsentDecision.create(snapshotText: 'x');
      final b = ConsentDecision.create(snapshotText: 'x');

      expect(a.requestId, matches(uuidV4));
      expect(b.requestId, matches(uuidV4));
      expect(a.requestId, isNot(equals(b.requestId)));
    });

    test('mints distinct ids across many calls (no collisions)', () {
      final ids = List<String>.generate(
        1000,
        (_) => ConsentDecision.create(snapshotText: 'x').requestId,
      ).toSet();

      expect(ids, hasLength(1000));
    });

    test('stamps confirmedAt at creation time', () {
      final before = DateTime.now();
      final decision = ConsentDecision.create(snapshotText: 'x');
      final after = DateTime.now();

      expect(
        decision.confirmedAt.millisecondsSinceEpoch,
        inInclusiveRange(
          before.millisecondsSinceEpoch,
          after.millisecondsSinceEpoch,
        ),
      );
    });

    test('binds snapshotText by value; a later source edit cannot mutate it',
        () {
      var source = 'original consent text';
      final decision = ConsentDecision.create(snapshotText: source);

      // Editing the source variable after the decision is made must not change
      // the captured snapshot: consent is to the exact text confirmed.
      source = 'tampered text';

      expect(decision.snapshotText, 'original consent text');
      expect(source, 'tampered text');
    });
  });

  group('ConsentDecision single-use latch', () {
    test('consume() returns true exactly once, then false forever', () {
      final decision = ConsentDecision.create(snapshotText: 'x');

      expect(decision.isConsumed, isFalse);
      expect(decision.consume(), isTrue);
      expect(decision.isConsumed, isTrue);
      expect(decision.consume(), isFalse);
      expect(decision.consume(), isFalse);
      expect(decision.isConsumed, isTrue);
    });

    test('each decision has an independent latch', () {
      final a = ConsentDecision.create(snapshotText: 'x');
      final b = ConsentDecision.create(snapshotText: 'x');

      expect(a.consume(), isTrue);
      // Consuming a must not affect b.
      expect(b.isConsumed, isFalse);
      expect(b.consume(), isTrue);
    });
  });
}
