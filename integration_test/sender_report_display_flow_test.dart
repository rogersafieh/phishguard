// Dense device steps: one action per line is easier to review than wrapped.
// ignore_for_file: lines_longer_than_80_chars

// Features 016, 017 and 018 on a device (PRD Amendment 010): the phone number
// check, the report draft and the display settings in the real app.
//
// All three work on the phone only, so nothing here needs a stand-in server.
// Preferences are the device's own; the test clears them first and last.
//
//   flutter test integration_test/sender_report_display_flow_test.dart -d emulator-5556
// Add `--dart-define=LIVE_SHOTS=true` to print `LIVE_SHOT:<name>` and hold.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/features/display/display_settings_controller.dart';
import 'package:phishguard/features/report_draft/report_draft_screen.dart';
import 'package:phishguard/features/settings/app_language.dart';
import 'package:phishguard/l10n/app_localizations_he.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/support/harness.dart';

const bool kShots = bool.fromEnvironment('LIVE_SHOTS');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final he = AppLocalizationsHe();

  Future<void> shot(WidgetTester tester, String name) async {
    if (!kShots) {
      return;
    }
    await tester.pumpAndSettle();
    debugPrint('LIVE_SHOT:$name');
    await Future<void>.delayed(const Duration(seconds: 4));
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> scrollTop(WidgetTester tester) async {
    final scrollable = find.byType(Scrollable).first;
    await tester.drag(scrollable, const Offset(0, 4000));
    await tester.pumpAndSettle();
  }

  /// Taps the app bar's back button (its tooltip is Hebrew in this app).
  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  /// Types [text] into the field with [key]; sets the controller if the fake
  /// keyboard entry does not reach it on a device.
  Future<void> typeInto(WidgetTester tester, String key, String text) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(Key(key)), text);
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byKey(Key(key)));
    if (field.controller!.text != text) {
      field.controller!.text = text;
      await tester.pumpAndSettle();
    }
    expect(field.controller!.text, text, reason: key);
  }

  Future<void> checkNumber(WidgetTester tester, String number) async {
    await scrollTop(tester);
    await tester.tap(find.byKey(const Key('phone-field')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('phone-field')), number);
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(
      find.byKey(const Key('phone-field')),
    );
    // On a device the real keyboard connection can drop a second fake entry
    // after a check has unfocused the field; the text is then set directly.
    if (field.controller!.text != number) {
      field.controller!.text = number;
      await tester.pumpAndSettle();
    }
    debugPrint('PHONE typed=${field.controller!.text}');
    expect(field.controller!.text, number);
    await tap(tester, find.byKey(const Key('phone-check')));
    final shown = find.byKey(const Key('phone-display'));
    debugPrint(
      'PHONE shown=${shown.evaluate().isEmpty ? '-' : tester.widget<Text>(shown).data}',
    );
  }

  Future<void> start(WidgetTester tester, SharedPreferences prefs) async {
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: <Override>[
          ...offlineSafeOverrides(),
          languagePreferenceStoreProvider.overrideWithValue(
            LanguagePreferenceStore(prefs),
          ),
          displayPreferenceStoreProvider.overrideWithValue(
            DisplayPreferenceStore(prefs),
          ),
          // The shot is dated, so the draft shows a fixed day.
          reportDraftClockProvider.overrideWithValue(
            () => DateTime(2026, 12, 28),
          ),
        ],
        child: PhishGuardApp(router: createAppRouter()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'J-016/017/018: phone check, report draft and display settings on a device',
    (tester) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      await start(tester, prefs);

      // ---- Feature 016: the phone number check --------------------------------
      await tester.ensureVisible(find.byKey(const Key('home-phone')));
      await tester.pumpAndSettle();
      await shot(tester, 'home-tools');
      await tap(tester, find.byKey(const Key('home-phone')));
      expect(find.text(he.phoneTitle), findsWidgets);
      await shot(tester, 'phone-01-empty');

      await typeInto(tester, 'phone-field', '+972 50 123 4567');
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const Key('phone-check')));
      expect(find.text('050-1234567'), findsOneWidget);
      expect(find.text('מספר סלולרי ישראלי'), findsOneWidget);
      await shot(tester, 'phone-02-mobile');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
      await tester.pumpAndSettle();
      await shot(tester, 'phone-03-limits');

      await checkNumber(tester, '+44 7911 123456');
      expect(find.byKey(const Key('phone-country')), findsOneWidget);
      await shot(tester, 'phone-04-foreign');

      await checkNumber(tester, '1-900-123-456');
      expect(find.byKey(const Key('phone-result')), findsOneWidget);

      await checkNumber(tester, 'call me');
      expect(find.byKey(const Key('phone-problem')), findsOneWidget);
      await shot(tester, 'phone-05-problem');
      await back(tester);
      await tester.pumpAndSettle();

      // ---- Feature 017: the report draft ---------------------------------------
      await tap(tester, find.byKey(const Key('home-report-draft')));
      expect(find.byKey(const Key('report-draft-form')), findsOneWidget);
      await shot(tester, 'draft-01-form');

      await tap(tester, find.byKey(const Key('report-draft-channel-whatsapp')));
      await tap(
        tester,
        find.byKey(const Key('report-draft-action-clickedLink')),
      );
      await tap(
        tester,
        find.byKey(const Key('report-draft-action-enteredCard')),
      );
      await tap(tester, find.byKey(const Key('report-draft-action-sentMoney')));
      await typeInto(tester, 'report-draft-amount', '350');
      await typeInto(tester, 'report-draft-sender', '050-1234567');
      await typeInto(
        tester,
        'report-draft-link',
        'https://post-il.example/track?id=7',
      );
      await typeInto(
        tester,
        'report-draft-description',
        'קיבלתי הודעה על חבילה, שילמתי בכרטיס 4580 1234 1234 1234',
      );
      await tester.pumpAndSettle();
      // Close the keyboard so the pictures show the form, not the keys.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await scrollTop(tester);
      await shot(tester, 'draft-02-filled');
      await tester.ensureVisible(find.byKey(const Key('report-draft-amount')));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -350));
      await tester.pumpAndSettle();
      await shot(tester, 'draft-02b-details');

      await tap(tester, find.byKey(const Key('report-draft-create')));
      expect(find.byKey(const Key('report-draft-preview')), findsOneWidget);
      final draft = tester
          .widget<SelectableText>(find.byKey(const Key('report-draft-text')))
          .data!;
      expect(draft, contains('hxxps://post-il[.]example/track?id=7'));
      expect(draft, contains('[מספר כרטיס הוסר]'));
      expect(draft, isNot(contains('4580')));
      await scrollTop(tester);
      await shot(tester, 'draft-03-preview');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await tester.pumpAndSettle();
      await shot(tester, 'draft-04-actions');
      await tap(tester, find.byKey(const Key('report-draft-copy')));
      expect(find.text(he.reportDraftCopied), findsOneWidget);
      await shot(tester, 'draft-05-copied');
      await back(tester);
      await tester.pumpAndSettle();

      // ---- Feature 018: display and text size ----------------------------------
      await tap(tester, find.byKey(const Key('home-display')));
      expect(find.text(he.displayTitle), findsWidgets);
      await shot(tester, 'display-01-default');
      await tap(tester, find.byKey(const Key('display-mode-dark')));
      await tap(tester, find.byKey(const Key('display-text-larger')));
      await scrollTop(tester);
      await shot(tester, 'display-02-dark-larger');
      expect(prefs.getString(displayModeKey), 'dark');
      expect(prefs.getString(textSizeKey), 'larger');
      await back(tester);
      await tester.pumpAndSettle();
      await scrollTop(tester);
      await shot(tester, 'home-dark-larger');
      await tester.ensureVisible(find.byKey(const Key('home-display')));
      await tester.pumpAndSettle();
      await shot(tester, 'home-dark-larger-tools');

      // A restart keeps the choice.
      await start(tester, prefs);
      expect(
        Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
        Brightness.dark,
      );
      await shot(tester, 'home-after-restart');

      await tester.ensureVisible(find.byKey(const Key('home-display')));
      await tap(tester, find.byKey(const Key('home-display')));
      await tap(tester, find.byKey(const Key('display-reset')));
      expect(
        Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
        Brightness.light,
      );
      await scrollTop(tester);
      await shot(tester, 'display-03-reset');

      await prefs.clear();
    },
  );
}
