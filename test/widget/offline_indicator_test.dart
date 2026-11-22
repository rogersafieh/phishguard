// T085: the offline indicator follows the connectivity provider in both
// directions (FR-015).
//
// It is a persistent banner, not a toast: it must appear while offline and
// disappear once connectivity returns, without the user doing anything.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/features/input/offline_indicator.dart';

import '../support/harness.dart';

void main() {
  /// A fake whose state the test drives, torn down with the test.
  FakeConnectivityService connectivity({required bool online}) {
    final fake = FakeConnectivityService(online: online);
    addTearDown(fake.dispose);
    return fake;
  }

  testWidgets('appears when connectivity reports offline', (tester) async {
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(
        connectivity: connectivity(online: false),
      ),
      initialLocation: '/input',
    );

    expect(find.text(he.offlineBannerTitle), findsOneWidget);
    expect(find.text(he.offlineBannerBody), findsOneWidget);
  });

  testWidgets('is absent when connectivity reports online', (tester) async {
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(
        connectivity: connectivity(online: true),
      ),
      initialLocation: '/input',
    );

    expect(find.text(he.offlineBannerTitle), findsNothing);
    expect(find.byType(OfflineIndicator), findsOneWidget);
  });

  testWidgets('appears when the device goes offline mid-session',
      (tester) async {
    final fake = connectivity(online: true);
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(connectivity: fake),
      initialLocation: '/input',
    );
    expect(find.text(he.offlineBannerTitle), findsNothing);

    fake.setOnline(value: false);
    await tester.pumpAndSettle();

    expect(find.text(he.offlineBannerTitle), findsOneWidget);
  });

  testWidgets('disappears again when connectivity returns', (tester) async {
    final fake = connectivity(online: false);
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(connectivity: fake),
      initialLocation: '/input',
    );
    expect(find.text(he.offlineBannerTitle), findsOneWidget);

    fake.setOnline(value: true);
    await tester.pumpAndSettle();

    expect(find.text(he.offlineBannerTitle), findsNothing);
  });

  testWidgets('survives repeated transitions without duplicating',
      (tester) async {
    final fake = connectivity(online: true);
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(connectivity: fake),
      initialLocation: '/input',
    );

    for (var i = 0; i < 3; i += 1) {
      fake.setOnline(value: false);
      await tester.pumpAndSettle();
      expect(find.text(he.offlineBannerTitle), findsOneWidget);

      fake.setOnline(value: true);
      await tester.pumpAndSettle();
      expect(find.text(he.offlineBannerTitle), findsNothing);
    }
  });

  testWidgets('composition keeps working while the banner is shown',
      (tester) async {
    // FR-015: offline blocks sending, never typing.
    final api = FakeAnalysisApi();
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(
        api: api,
        connectivity: connectivity(online: false),
      ),
      initialLocation: '/input',
    );

    await tester.enterText(find.byType(TextField), 'הודעה חשודה');
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'הודעה חשודה',
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, he.inputContinueAction),
          )
          .onPressed,
      isNotNull,
      reason: 'continuing to the consent step is allowed offline',
    );
    expect(api.sentBodies, isEmpty);
  });

  testWidgets('also shows on the consent step, which is inside the shell',
      (tester) async {
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(
        connectivity: connectivity(online: false),
      ),
      initialLocation: '/consent',
    );

    expect(find.text(he.offlineBannerTitle), findsOneWidget);
    expect(find.text(he.consentTitle), findsOneWidget);
  });
}
