// T433: the whole FR-24 link-check journey, on a device.
//
// HOW TO RUN: `flutter test integration_test -d <device>` with a connected
// Android device or emulator. NOT part of the headless `flutter test` run.
//
// The API is stubbed here, so this exercises the client's navigation,
// provider scope and consent gate without a server. The real end-to-end
// check — against a local Worker with no Anthropic key — is the emulator run
// recorded in tasks.md T436.
//
// What this adds over the widget tests: one continuous navigation stack from
// a cold launch, which is where a route-level mistake (a lost provider scope,
// a shell that swallows a push) would show up.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/analysis/install_token.dart';
import 'package:phishguard/data/connectivity/connectivity_service.dart';
import 'package:phishguard/data/urlcheck/url_check_api.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_he.dart';

import '../test/support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final AppLocalizations l10n = AppLocalizationsHe();
  const suspicious = 'https://bankleumi.co.il.evil.ru/login?token=abc123';

  Future<FakeUrlCheckApi> launch(
    WidgetTester tester, {
    FakeUrlCheckApi? api,
    bool online = true,
  }) async {
    final fake = api ?? FakeUrlCheckApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          urlCheckApiProvider.overrideWithValue(fake),
          installTokenProvider.overrideWith((ref) async => 'a' * 40),
          connectivityServiceProvider
              .overrideWithValue(FakeConnectivityService(online: online)),
        ],
        // A fresh router per test: these run in one isolate, and a GoRouter
        // owns its history, so reusing the app-wide one would start each test
        // wherever the previous finished instead of cold-launching at /home.
        child: PhishGuardApp(router: createAppRouter()),
      ),
    );
    await tester.pumpAndSettle();
    return fake;
  }

  group('home → link check → findings', () {
    testWidgets('reaches findings and shows the real registrable domain',
        (tester) async {
      final api = await launch(tester);

      // S01 offers both checks (FR-01 as amended).
      expect(find.text(l10n.homeStartAction), findsOneWidget);
      expect(find.text(l10n.homeCheckLinkAction), findsOneWidget);

      await tapScrolled(tester, find.text(l10n.homeCheckLinkAction));
      expect(find.text(l10n.linkInputFieldLabel), findsOneWidget);
      expect(api.sentBodies, isEmpty, reason: 'navigation must not transmit');

      await tester.enterText(find.byType(TextField), suspicious);
      await tester.pumpAndSettle();

      // The disclosure is on screen BEFORE the send.
      expect(find.text(l10n.linkConsentTokenWarning), findsOneWidget);
      expect(api.sentBodies, isEmpty, reason: 'typing must not transmit');

      await tapScrolled(tester, find.text(l10n.linkConsentConfirmAction));

      // Exactly one send, carrying exactly what was shown.
      expect(api.sentTexts, <String>[suspicious]);

      // And the findings name the domain that was actually registered.
      expect(find.text(l10n.linkResultDomainHeading), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is Text && (w.data ?? '').contains('evil.ru'),
        ),
        findsWidgets,
      );
      expect(find.text(l10n.linkResultNotVerdictNotice), findsOneWidget);
    });

    testWidgets('leaving before confirming transmits nothing', (tester) async {
      final api = await launch(tester);
      await tapScrolled(tester, find.text(l10n.homeCheckLinkAction));
      await tester.enterText(find.byType(TextField), suspicious);
      await tester.pumpAndSettle();

      await tapScrolled(tester, find.text(l10n.reportBackHomeAction));

      expect(find.text(l10n.homeStartAction), findsOneWidget);
      expect(api.sentBodies, isEmpty, reason: 'KPI-6: zero sends on refusal');
    });

    testWidgets('a second check needs its own confirmation', (tester) async {
      // Consent is single-use: returning for another check must go through
      // the gate again (Constitution II).
      final api = await launch(tester);
      await tapScrolled(tester, find.text(l10n.homeCheckLinkAction));
      await tester.enterText(find.byType(TextField), suspicious);
      await tester.pumpAndSettle();
      await tapScrolled(tester, find.text(l10n.linkConsentConfirmAction));
      expect(api.sentBodies, hasLength(1));

      await tapScrolled(tester, find.text(l10n.linkResultNewCheckAction));

      // Back on the paste screen with an empty field — nothing carried over,
      // and nothing sent by the navigation itself.
      expect(find.text(l10n.linkInputFieldLabel), findsOneWidget);
      expect(api.sentBodies, hasLength(1));

      await tester.enterText(find.byType(TextField), 'https://example.com/');
      await tester.pumpAndSettle();
      await tapScrolled(tester, find.text(l10n.linkConsentConfirmAction));

      expect(api.sentTexts, <String>[suspicious, 'https://example.com/']);
      // Each send carried its own requestId.
      expect(
        api.sentBodies[0]['requestId'],
        isNot(api.sentBodies[1]['requestId']),
      );
    });

    testWidgets('text with no usable URL says so', (tester) async {
      final api = FakeUrlCheckApi(
        response: validCheckUrlJson(urls: <Map<String, dynamic>>[]),
      );
      await launch(tester, api: api);
      await tapScrolled(tester, find.text(l10n.homeCheckLinkAction));
      await tester.enterText(find.byType(TextField), 'אין כאן קישור בכלל');
      await tester.pumpAndSettle();
      await tapScrolled(tester, find.text(l10n.linkConsentConfirmAction));

      expect(find.text(l10n.linkResultNoUrlTitle), findsOneWidget);
      expect(find.text(l10n.linkResultNoUrlBody), findsOneWidget);
    });

    testWidgets('a failure shows no findings and offers a retry',
        (tester) async {
      final api = FakeUrlCheckApi(error: const NetworkError());
      await launch(tester, api: api);
      await tapScrolled(tester, find.text(l10n.homeCheckLinkAction));
      await tester.enterText(find.byType(TextField), suspicious);
      await tester.pumpAndSettle();
      await tapScrolled(tester, find.text(l10n.linkConsentConfirmAction));

      expect(find.text(l10n.failureNetwork), findsOneWidget);
      expect(find.text(l10n.linkResultDomainHeading), findsNothing);
      expect(find.text(l10n.failureRetryNeedsConsentNotice), findsOneWidget);
    });

    testWidgets('the in-flight state is visible while the check runs',
        (tester) async {
      final api = FakeUrlCheckApi()..gate = Completer<void>();
      await launch(tester, api: api);
      await tapScrolled(tester, find.text(l10n.homeCheckLinkAction));
      await tester.enterText(find.byType(TextField), suspicious);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text(l10n.linkConsentConfirmAction));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.linkConsentConfirmAction));
      // A progress indicator animates forever, so pump frames rather than
      // settling.
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text(l10n.linkCheckProgressTitle), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      api.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text(l10n.linkResultDomainHeading), findsOneWidget);
    });

    testWidgets('offline blocks the send and queues nothing', (tester) async {
      final api = await launch(tester, online: false);
      await tapScrolled(tester, find.text(l10n.homeCheckLinkAction));
      await tester.enterText(find.byType(TextField), suspicious);
      await tester.pumpAndSettle();

      expect(find.text(l10n.offlineConfirmBlocked), findsOneWidget);
      await tester.ensureVisible(find.text(l10n.linkConsentConfirmAction));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.linkConsentConfirmAction));
      await tester.pumpAndSettle();

      expect(api.sentBodies, isEmpty);
      // Still on the paste screen — a blocked send does not navigate.
      expect(find.text(l10n.linkInputFieldLabel), findsOneWidget);
    });
  });

  group('the message flow still works alongside it', () {
    testWidgets('the AI message check is unaffected', (tester) async {
      // Guards the regression that matters most: adding a second entry point
      // must not have broken the first (Constitution IX).
      await launch(tester);
      await tapScrolled(tester, find.text(l10n.homeStartAction));
      expect(find.text(l10n.inputFieldLabel), findsOneWidget);
    });
  });
}
