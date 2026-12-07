// Dense device steps: one action per line is easier to review than wrapped.
// ignore_for_file: lines_longer_than_80_chars

// Feature 009, T923: FR-30 on a device, in Hebrew and in English.
//
// The real app, router and widgets, with the development routes on and the
// SYNTHETIC verifiers of dev/references. The language comes from an in-memory
// preferences store, so the device's stored choice is never touched. Nothing
// is sent: the verifiers answer from memory, and the journey tests record
// the handoff instead of opening a browser.
//
// The last test uses the real platform channel: an unknown id is refused,
// and the listed Israel Post destination opens in the browser (a public home
// page, with nothing appended). It runs last because the app then goes to the
// background.
//
// Screenshots: with `--dart-define=REFERENCE_SHOTS=true` it prints
// `REFERENCE_SHOT:<language>-<name>` and holds the view for a host-side
// `adb exec-out screencap`.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/domain/references/destinations.dart';
import 'package:phishguard/domain/references/registry.dart';
import 'package:phishguard/features/evidence/evidence_summary_screen.dart';
import 'package:phishguard/features/references/official_site_launcher.dart';
import 'package:phishguard/features/references/references_dev_flag.dart';
import 'package:phishguard/features/references/references_providers.dart';
import 'package:phishguard/features/settings/app_language.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';
import 'package:phishguard/l10n/app_localizations_he.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../dev/references/mock_verifiers.dart';
import '../test/support/harness.dart' show offlineSafeOverrides;

const bool kShots = bool.fromEnvironment('REFERENCE_SHOTS');

const messages = <String, String>{
  'he': 'דואר ישראל: החבילה RR 123 456 785 ZZ ממתינה לתשלום מכס. לתשלום: https://parcel-il.example/pay\n'
      'משטרת ישראל: נרשם לחובתך דוח תנועה מספר 99900054321. לתשלום: https://police-fines.example\n'
      'משלוח נוסף: EE271828189ZZ',
  'en': 'Israel Post: parcel RR 123 456 785 ZZ is held for customs. Pay: https://parcel-il.example/pay\n'
      'Israel Police: a traffic fine no. 99900054321 is registered to you. Pay: https://police-fines.example\n'
      'Another item: EE271828189ZZ',
};

final class RecordingLauncher implements OfficialSiteLauncher {
  final List<OfficialDestination> opened = <OfficialDestination>[];

  @override
  Future<bool> open(OfficialDestination destination) async {
    opened.add(destination);
    return true;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final language in ['he', 'en']) {
    final t = language == 'he' ? AppLocalizationsHe() : AppLocalizationsEn() as AppLocalizations;

    Future<void> shot(String name) async {
      if (!kShots) return;
      debugPrint('REFERENCE_SHOT:$language-$name');
      await Future<void>.delayed(const Duration(seconds: 4));
    }

    Future<void> show(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await show(tester, finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Finder key(String k) => find.byKey(Key(k));

    String state(WidgetTester tester, String k) => tester
        .widgetList<Text>(find.descendant(of: key(k), matching: find.byType(Text)))
        .map((w) => w.data ?? '')
        .join(' | ');

    Future<void> back(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    testWidgets('$language: find, detail, copy, handoff, synthetic checks, summary card', (tester) async {
      SharedPreferences.setMockInitialValues({uiLanguageKey: language});
      final preferences = await SharedPreferences.getInstance();
      final launcher = RecordingLauncher();
      final router = createAppRouter(officialReferences: true);
      final container = ProviderContainer(
        overrides: [
          ...offlineSafeOverrides(),
          languagePreferenceStoreProvider.overrideWithValue(LanguagePreferenceStore(preferences)),
          officialReferencesEnabledProvider.overrideWithValue(true),
          referenceVerifiersProvider.overrideWithValue(syntheticVerifiers(delay: const Duration(milliseconds: 600))),
          officialSiteLauncherProvider.overrideWithValue(launcher),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: PhishGuardApp(router: router)));
      await tester.pumpAndSettle();
      final expected = language == 'he' ? TextDirection.rtl : TextDirection.ltr;

      // Home: the development entry.
      await show(tester, key('references-dev-entry'));
      expect(find.text(t.refDevNotice), findsOneWidget);
      await shot('01-home-dev-entry');

      // Find.
      await tap(tester, key('references-dev-entry'));
      expect(Directionality.of(tester.element(find.text(t.refFindTitle))), expected);
      await tester.enterText(key('references-input'), messages[language]!);
      await tester.pumpAndSettle();
      await shot('02-find-input');
      await tap(tester, key('references-find'));
      expect(find.text(t.refFoundCount(3)), findsOneWidget);
      await show(tester, find.text(t.refFoundCount(3)));
      await shot('03-found');
      await show(tester, key('reference-item-1'));
      await shot('04-found-fine');

      // Detail of the postal number: not checked yet.
      await tap(tester, key('reference-open-0'));
      expect(tester.widget<Text>(key('reference-detail-value')).data, bidiIsolateHost(kSyntheticPostalRecord));
      expect(state(tester, 'reference-state-verification'), t.refStateNotChecked(t.refOrgIsraelPost));
      await shot('05-detail');
      await show(tester, key('reference-official-host'));
      // Both messages' link hosts, inert; never the official one.
      expect(tester.widget<Text>(key('reference-message-hosts')).data, '${bidiIsolateHost('parcel-il.example')}, ${bidiIsolateHost('police-fines.example')}');
      expect(find.text(t.refMessageHostsDifferent), findsOneWidget);
      await shot('06-official-vs-message');

      // Copy: the number only.
      await tap(tester, key('reference-copy'));
      // The test reads the device clipboard back; the app never reads it.
      expect((await Clipboard.getData(Clipboard.kTextPlain))?.text, kSyntheticPostalRecord);
      await shot('07-copied');
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Handoff: the confirmation, then exactly the listed destination.
      await tap(tester, key('reference-open-official'));
      expect(find.text(t.refHandoffDialogTitle(t.refOrgIsraelPost)), findsOneWidget);
      await shot('08-handoff-confirm');
      await tester.tap(key('reference-handoff-confirm'));
      await tester.pumpAndSettle();
      expect(launcher.opened.single.url, 'https://www.israelpost.co.il/');

      // Synthetic check: a record, labelled synthetic, never verified.
      await tap(tester, key('reference-check'));
      expect(state(tester, 'reference-state-verification'), startsWith(t.refStateRecordSynthetic));
      expect(state(tester, 'reference-state-verification'), isNot(contains(t.refStateRecordVerified(t.refOrgIsraelPost))));
      await show(tester, key('reference-state-verification'));
      await shot('09-synthetic-record');
      await back(tester);

      // The fine number: no documented format; no synthetic record.
      await tap(tester, key('reference-open-1'));
      expect(state(tester, 'reference-state-format'), t.refFormatNone);
      await tap(tester, key('reference-check'));
      expect(state(tester, 'reference-state-verification'), t.refStateNoRecordSynthetic);
      await show(tester, key('reference-state-verification'));
      await shot('10-fine-no-record');
      await back(tester);

      // The third number: the mock simulates an outage: "unavailable".
      await tap(tester, key('reference-open-2'));
      await tap(tester, key('reference-check'));
      expect(state(tester, 'reference-state-verification'), t.refStateServiceUnavailable);
      await show(tester, key('reference-state-verification'));
      await shot('11-outage');
      await back(tester);
      await back(tester);

      // The evidence summary of the same text: a separate development card.
      unawaited(router.push('/evidence', extra: EvidenceOpening(subject: messages[language]!)));
      await tester.pumpAndSettle();
      final card = key('evidence-section-references');
      await show(tester, card);
      expect(find.descendant(of: card, matching: find.text(t.refFoundCount(3))), findsOneWidget);
      expect(find.byKey(const ValueKey('evidence-section-aiAnalysis')), findsOneWidget);
      await shot('12-summary-card');
      await show(tester, find.descendant(of: card, matching: key('reference-rules')));
      await shot('13-summary-card-rules');
      expect(launcher.opened, hasLength(1));
    });
  }

  testWidgets('the real channel: an unknown id is refused; the listed destination opens', (tester) async {
    const channel = MethodChannel(kOfficialSiteChannel);
    expect(await channel.invokeMethod<bool>('open', {'id': 'https://parcel-il.example/pay'}), isFalse);
    expect(await channel.invokeMethod<bool>('open', {'id': 'not-listed'}), isFalse);
    expect(await channel.invokeMethod<bool>('open', <String, Object>{}), isFalse);

    final opened = await const PlatformOfficialSiteLauncher().open(israelPostProfile.destination);
    expect(opened, isTrue);
    if (kShots) {
      debugPrint('REFERENCE_SHOT:device-14-browser-official-site');
      await Future<void>.delayed(const Duration(seconds: 8));
    }
  });
}
