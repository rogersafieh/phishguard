// Shared scaffolding for the Feature 009 widget tests. Not a test file.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/domain/references/destinations.dart';
import 'package:phishguard/domain/references/reference.dart';
import 'package:phishguard/domain/references/verification.dart';
import 'package:phishguard/features/references/official_site_launcher.dart';
import 'package:phishguard/features/references/references_dev_flag.dart';
import 'package:phishguard/features/references/references_providers.dart';
import 'package:phishguard/features/settings/app_language.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/harness.dart';

/// The English strings.
final AppLocalizations en = AppLocalizationsEn();

/// A synthetic Israel Post message: an S10 number and a look-alike link.
const String kPostMessage =
    'דואר ישראל: החבילה RR 123 456 785 ZZ ממתינה לתשלום מכס של 12.90 ש"ח. '
    'לתשלום: https://parcel-il.example/pay';

/// A synthetic Israel Police message: a fine number and a look-alike link.
const String kFineMessage =
    'משטרת ישראל: נרשם לחובתך דוח תנועה מספר 99900012345. '
    'לתשלום: https://police-fines.example/pay';

/// Records the destinations it is asked to open.
final class RecordingLauncher implements OfficialSiteLauncher {
  /// Creates the launcher; [result] is what every open returns.
  RecordingLauncher({this.result = true});

  /// What every open returns.
  bool result;

  /// The destinations opened, in order.
  final List<OfficialDestination> opened = <OfficialDestination>[];

  @override
  Future<bool> open(OfficialDestination destination) async {
    opened.add(destination);
    return result;
  }
}

/// A TEST-ONLY verifier that claims an authorised integration, to check the
/// wording of state 5. No such verifier exists in lib/ or dev/.
final class AuthorisedTestVerifier implements ReferenceVerifier {
  /// Creates it; [provenance] is put on its records.
  const AuthorisedTestVerifier({
    this.provenance = RecordProvenance.authorisedIntegration,
  });

  /// The provenance its records carry.
  final RecordProvenance provenance;

  @override
  String get id => 'test-authorised';

  @override
  bool get isSynthetic => false;

  @override
  bool get offersCheck => true;

  @override
  Future<VerificationOutcome> verify(ReferenceCandidate c) async => RecordFound(
        ReferenceRecord(
          organisation: c.organisation,
          kind: c.kind,
          value: c.value,
          status: RecordStatus.postalInTransit,
          checkedAt: DateTime.utc(2026, 12, 8, 9, 30),
          verifierId: id,
          provenance: provenance,
        ),
      );
}

/// Starts the app with FR-30 enabled, in [language].
Future<GoRouter> startReferences(
  WidgetTester tester, {
  String language = 'he',
  bool enabled = true,
  Map<OrganisationId, ReferenceVerifier>? verifiers,
  OfficialSiteLauncher? launcher,
  double textScale = 1,
}) async {
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  SharedPreferences.setMockInitialValues({uiLanguageKey: language});
  final prefs = await SharedPreferences.getInstance();
  final router = createAppRouter(officialReferences: enabled);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        ...offlineSafeOverrides(),
        languagePreferenceStoreProvider.overrideWithValue(
          LanguagePreferenceStore(prefs),
        ),
        officialReferencesEnabledProvider.overrideWithValue(enabled),
        if (verifiers != null)
          referenceVerifiersProvider.overrideWithValue(verifiers),
        officialSiteLauncherProvider.overrideWithValue(
          launcher ?? RecordingLauncher(),
        ),
      ],
      child: PhishGuardApp(router: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

/// Opens S08a from home, pastes [text] and finds the numbers.
Future<void> findIn(WidgetTester tester, String text) async {
  await tapScrolled(tester, find.byKey(const Key('references-dev-entry')));
  await tester.enterText(find.byKey(const Key('references-input')), text);
  await tester.pumpAndSettle();
  await tapScrolled(tester, find.byKey(const Key('references-find')));
}

/// The text of the state row under [key].
String stateText(WidgetTester tester, String key) {
  final texts = tester
      .widgetList<Text>(
        find.descendant(of: find.byKey(Key(key)), matching: find.byType(Text)),
      )
      .map((t) => t.data ?? '')
      .toList();
  return texts.join(' | ');
}

/// Captures clipboard writes; returns the list they land in.
List<String> captureClipboard(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return copied;
}

/// Runs the accessibility guidelines over the current screen.
Future<void> expectAccessible(WidgetTester tester) async {
  final handle = tester.ensureSemantics();
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  handle.dispose();
}

/// Lets an unawaited push settle.
Future<void> settle(WidgetTester tester, Future<Object?> push) async {
  unawaited(push);
  await tester.pumpAndSettle();
}
