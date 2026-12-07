// Shared scaffolding for the Feature 008 widget tests. Not a test file.

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/domain/community/campaigns.dart';
import 'package:phishguard/features/community/community_dev_flag.dart';
import 'package:phishguard/features/community/community_providers.dart';
import 'package:phishguard/features/settings/app_language.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../dev/community/synthetic_reports.dart';
import '../../support/harness.dart';

/// The English strings.
final AppLocalizations en = AppLocalizationsEn();

/// The fixed clock of the community tests.
final DateTime communityNow = DateTime.utc(2026, 12, 7, 14, 37, 12);

/// Starts the app with FR-28 enabled, in [language], at [initialLocation].
Future<GoRouter> startCommunity(
  WidgetTester tester, {
  String language = 'he',
  String initialLocation = '/home',
  bool enabled = true,
  double textScale = 1,
}) async {
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  SharedPreferences.setMockInitialValues({uiLanguageKey: language});
  final prefs = await SharedPreferences.getInstance();
  final router = createAppRouter(
    initialLocation: initialLocation,
    communityReports: enabled,
  );
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        ...offlineSafeOverrides(),
        languagePreferenceStoreProvider.overrideWithValue(
          LanguagePreferenceStore(prefs),
        ),
        communityReportsEnabledProvider.overrideWithValue(enabled),
        communityClockProvider.overrideWithValue(() => communityNow),
        communityRandomProvider.overrideWithValue(Random(7)),
        devQueueFactoryProvider.overrideWithValue(seededDevQueue),
      ],
      child: PhishGuardApp(router: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

/// The development queue's current entries.
List<QueueEntry> queueEntries(WidgetTester tester) => ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    ).read(devQueueProvider);

/// The entries submitted in this test (not the synthetic seed).
List<QueueEntry> submitted(WidgetTester tester) => [
      for (final e in queueEntries(tester))
        if (!e.report.synthetic) e,
    ];

/// The `onPressed` of the [ButtonStyleButton] under [key].
VoidCallback? pressHandler(WidgetTester tester, String key) => tester
    .widget<ButtonStyleButton>(
      find.descendant(
        of: find.byKey(Key(key)),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
    )
    .onPressed;

/// Runs the accessibility guidelines over the current screen.
Future<void> expectAccessible(WidgetTester tester) async {
  final handle = tester.ensureSemantics();
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  handle.dispose();
}
