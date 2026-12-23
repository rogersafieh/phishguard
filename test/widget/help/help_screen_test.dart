// Feature 014 (FR-32), T010: the help screen.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/help/dialer.dart';
import 'package:phishguard/data/help/trusted_contact_store.dart';
import 'package:phishguard/domain/help/help_content.dart';
import 'package:phishguard/features/help/help_providers.dart';
import 'package:phishguard/features/help/help_screen.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/harness.dart';

class FakeDialer implements Dialer {
  FakeDialer({this.opens = true});

  final bool opens;
  final List<String> dialled = <String>[];

  @override
  Future<bool> dial(String number) async {
    dialled.add(number);
    return opens;
  }
}

void main() {
  late FakeDialer dialer;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
    dialer = FakeDialer();
  });

  Future<void> pump(
    WidgetTester tester, {
    Locale locale = const Locale('he'),
    TextScaler textScaler = TextScaler.noScaling,
  }) => pumpScreen(
    tester,
    const HelpScreen(),
    locale: locale,
    textScaler: textScaler,
    overrides: [
      dialerProvider.overrideWithValue(dialer),
      trustedContactStoreProvider.overrideWithValue(TrustedContactStore(prefs)),
    ],
  );

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the steps in order and both official numbers', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text(he.helpIntro), findsOneWidget);
    for (final step in kHelpSteps) {
      expect(find.text(step.he), findsOneWidget);
    }
    expect(find.byKey(const Key('help-dial-cyber')), findsOneWidget);
    expect(find.byKey(const Key('help-dial-police')), findsOneWidget);
    expect(find.text(he.helpBankNote), findsOneWidget);
    expect(find.text(he.helpDialNote), findsOneWidget);
  });

  testWidgets('tapping a number opens the dialler with it', (tester) async {
    await pump(tester);
    await tapKey(tester, 'help-dial-cyber');
    expect(dialer.dialled, <String>['119']);
  });

  testWidgets('when no dialler opens, says so with the number', (tester) async {
    dialer = FakeDialer(opens: false);
    await pump(tester);
    await tapKey(tester, 'help-dial-police');
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.textContaining('100'), findsWidgets);
  });

  testWidgets('adds a trusted person, stores it and can call it', (
    tester,
  ) async {
    await pump(tester);
    await tapKey(tester, 'help-trusted-add');
    await tester.enterText(
      find.byKey(const Key('help-trusted-name-field')),
      'דנה',
    );
    await tester.enterText(
      find.byKey(const Key('help-trusted-phone-field')),
      '050-123-4567',
    );
    await tapKey(tester, 'help-trusted-save');

    expect(find.byKey(const Key('help-trusted-name')), findsOneWidget);
    expect(prefs.getString(trustedPhoneKey), '0501234567');

    await tapKey(tester, 'help-trusted-call');
    expect(dialer.dialled, <String>['0501234567']);
  });

  testWidgets('an invalid number shows the error and saves nothing', (
    tester,
  ) async {
    await pump(tester);
    await tapKey(tester, 'help-trusted-add');
    await tester.enterText(
      find.byKey(const Key('help-trusted-name-field')),
      'דנה',
    );
    await tester.enterText(
      find.byKey(const Key('help-trusted-phone-field')),
      '123',
    );
    await tester.tap(find.byKey(const Key('help-trusted-save')));
    await tester.pumpAndSettle();

    expect(find.text(he.helpTrustedPhoneError), findsOneWidget);
    expect(prefs.getString(trustedPhoneKey), isNull);
  });

  testWidgets('a stored person is shown, and deleting needs confirmation', (
    tester,
  ) async {
    await prefs.setString(trustedNameKey, 'דנה');
    await prefs.setString(trustedPhoneKey, '0501234567');
    await pump(tester);
    expect(find.byKey(const Key('help-trusted-name')), findsOneWidget);

    await tapKey(tester, 'help-trusted-delete');
    await tapKey(tester, 'help-trusted-delete-cancel');
    expect(prefs.getString(trustedNameKey), 'דנה');

    await tapKey(tester, 'help-trusted-delete');
    await tapKey(tester, 'help-trusted-delete-confirm');
    expect(find.byKey(const Key('help-trusted-add')), findsOneWidget);
    expect(prefs.getKeys(), isEmpty);
  });

  testWidgets('works in English, left to right', (tester) async {
    final en = AppLocalizationsEn();
    await pump(tester, locale: const Locale('en'));
    expect(find.text(en.helpTitle), findsOneWidget);
    expect(find.text(en.helpDialAction('119')), findsOneWidget);
    final element = tester.element(find.byKey(const Key('help-dial-cyber')));
    expect(Directionality.of(element), TextDirection.ltr);
  });

  testWidgets('meets the accessibility guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('200% text: nothing overflows', (tester) async {
    await pump(tester, textScaler: const TextScaler.linear(2));
    expect(tester.takeException(), isNull);
  });
}
