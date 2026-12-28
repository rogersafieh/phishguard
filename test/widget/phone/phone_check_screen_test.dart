// Feature 016 (FR-34): the phone number check screen (S11).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/phone/phone_content.dart';
import 'package:phishguard/features/phone/phone_check_screen.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';

import '../../support/harness.dart';

final AppLocalizationsEn en = AppLocalizationsEn();

Future<void> pump(
  WidgetTester tester, {
  Locale locale = const Locale('he'),
  TextScaler textScaler = TextScaler.noScaling,
}) => pumpScreen(
  tester,
  const PhoneCheckScreen(),
  locale: locale,
  textScaler: textScaler,
  overrides: offlineSafeOverrides(),
);

Future<void> check(WidgetTester tester, String number) async {
  await tester.enterText(find.byKey(const Key('phone-field')), number);
  await tester.tap(find.byKey(const Key('phone-check')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('starts with the field, the button and the privacy notice', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text(he.phoneIntro), findsOneWidget);
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
    expect(find.byKey(const Key('phone-check')), findsOneWidget);
    expect(find.text(he.phoneOnDeviceNotice), findsOneWidget);
    expect(find.byKey(const Key('phone-result')), findsNothing);
    expect(find.byKey(const Key('phone-problem')), findsNothing);
  });

  testWidgets('an Israeli mobile number shows what the format says', (
    tester,
  ) async {
    await pump(tester);
    await check(tester, '+972 50 123 4567');

    expect(find.byKey(const Key('phone-result')), findsOneWidget);
    expect(find.text('050-1234567'), findsOneWidget);
    expect(find.text('מספר סלולרי ישראלי'), findsOneWidget);
    expect(find.text(he.phoneResultHeading), findsOneWidget);
    expect(find.text(he.phoneLimitsHeading), findsOneWidget);
    expect(find.text(kPhoneFindingText['mobile']!.he), findsOneWidget);
    expect(find.text(kPhoneFindingText['spoofing']!.he), findsOneWidget);
    expect(find.text(kPhoneFindingText['format-only']!.he), findsOneWidget);
    expect(find.byKey(const Key('phone-problem')), findsNothing);
  });

  testWidgets('the English interface uses English text', (tester) async {
    await pump(tester, locale: const Locale('en'));
    await check(tester, '03-5551234');

    expect(find.text('Israeli landline number'), findsOneWidget);
    expect(find.text(en.phoneResultHeading), findsOneWidget);
    expect(find.text(kPhoneFindingText['landline']!.en), findsOneWidget);
  });

  testWidgets('a foreign number names the country', (tester) async {
    await pump(tester, locale: const Locale('en'));
    await check(tester, '+44 7911 123456');

    expect(find.text('Number from outside Israel'), findsOneWidget);
    expect(find.text(en.phoneCountryLine('United Kingdom')), findsOneWidget);
    expect(find.text(kPhoneFindingText['international']!.en), findsOneWidget);
  });

  testWidgets('an empty field asks for a number', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const Key('phone-check')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('phone-problem')), findsOneWidget);
    expect(find.text('הקלידו או הדביקו מספר טלפון.'), findsOneWidget);
    expect(find.byKey(const Key('phone-result')), findsNothing);
  });

  testWidgets('text that is not a number is explained, not guessed', (
    tester,
  ) async {
    await pump(tester);
    await check(tester, 'call me');

    expect(find.byKey(const Key('phone-problem')), findsOneWidget);
    expect(find.byKey(const Key('phone-result')), findsNothing);
  });

  testWidgets('"check another" clears the field and the result', (
    tester,
  ) async {
    await pump(tester);
    await check(tester, '0501234567');
    expect(find.byKey(const Key('phone-result')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('phone-another')));
    await tester.tap(find.byKey(const Key('phone-another')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('phone-result')), findsNothing);
    final field = tester.widget<TextField>(
      find.byKey(const Key('phone-field')),
    );
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('a second check replaces the first result', (tester) async {
    await pump(tester);
    String shown() =>
        tester.widget<Text>(find.byKey(const Key('phone-display'))).data!;

    await check(tester, '0501234567');
    expect(shown(), '050-1234567');

    await check(tester, '072-1234567');
    expect(shown(), '072-1234567');
  });

  testWidgets(
    'the number is laid out left to right in a right-to-left screen',
    (tester) async {
      await pump(tester);
      await check(tester, '0501234567');

      final element = tester.element(find.byKey(const Key('phone-display')));
      expect(Directionality.of(element), TextDirection.ltr);
      final screen = tester.element(find.byType(PhoneCheckScreen));
      expect(Directionality.of(screen), TextDirection.rtl);
    },
  );

  testWidgets('the result is announced to a screen reader with the number', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    await check(tester, '0501234567');

    expect(
      find.bySemanticsLabel(he.phoneNumberSemantics('050-1234567')),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('does not break at 200% text size, with a long result', (
    tester,
  ) async {
    await pump(tester, textScaler: const TextScaler.linear(2));
    await check(tester, '072-1234567');

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('phone-result')), findsOneWidget);
  });

  testWidgets('"what to do if I was scammed" opens the help screen', (
    tester,
  ) async {
    final router = await pumpApp(
      tester,
      initialLocation: '/phone',
      overrides: offlineSafeOverrides(),
    );
    await check(tester, '0501234567');

    await tester.ensureVisible(find.byKey(const Key('phone-next-help')));
    await tester.tap(find.byKey(const Key('phone-next-help')));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/help');
  });

  testWidgets('"check the message itself" opens the message check', (
    tester,
  ) async {
    final router = await pumpApp(
      tester,
      initialLocation: '/phone',
      overrides: offlineSafeOverrides(),
    );
    await check(tester, '0501234567');

    await tester.ensureVisible(find.byKey(const Key('phone-next-message')));
    await tester.tap(find.byKey(const Key('phone-next-message')));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/input');
  });

  testWidgets('Home has an entry that opens the phone check', (tester) async {
    final router = await pumpApp(tester, overrides: offlineSafeOverrides());

    await tester.ensureVisible(find.byKey(const Key('home-phone')));
    expect(find.text(he.homePhoneAction), findsOneWidget);
    await tester.tap(find.byKey(const Key('home-phone')));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/phone');
    expect(find.text(he.phoneTitle), findsWidgets);
  });
}
