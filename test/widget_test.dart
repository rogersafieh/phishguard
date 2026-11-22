// App-level smoke test: the real app boots to S01 Home and lays out
// right-to-left.
//
// Deliberately uses the production `PhishGuardApp` with no provider overrides,
// so it catches wiring that only breaks in the real composition root — a
// missing localization delegate, a router with no initial match, a screen that
// needs a plugin at build time. Screen behaviour lives in test/widget/.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/features/home/home_screen.dart';

import 'support/harness.dart';

void main() {
  testWidgets('App boots to Home and defaults to RTL', (tester) async {
    // A fresh router, so adding a second test to this file cannot inherit
    // this one's navigation history (see PhishGuardApp.router).
    await tester.pumpWidget(
      ProviderScope(child: PhishGuardApp(router: createAppRouter())),
    );
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text(he.homeStartAction), findsOneWidget);

    // Constitution V: Hebrew-first, right-to-left for the whole tree.
    final element = tester.element(find.text(he.homeStartAction));
    expect(Directionality.of(element), TextDirection.rtl);
    expect(Localizations.localeOf(element).languageCode, 'he');
  });
}
