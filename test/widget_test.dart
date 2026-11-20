// Foundation smoke test: the app builds, lays out right-to-left, and shows
// the placeholder route. Real screen tests arrive in Phase 3 (T067+).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/app.dart';

void main() {
  testWidgets('App builds and defaults to RTL', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: PhishGuardApp()),
    );
    await tester.pumpAndSettle();

    expect(find.text('PhishGuard AI'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('PhishGuard AI'))),
        TextDirection.rtl);
  });
}
