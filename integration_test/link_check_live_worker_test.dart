// T436: the FR-24 flow against a REAL locally running Cloudflare Worker, on
// the Pixel 8 emulator, with NO Anthropic API key.
//
// This is the only test in the repository that performs a real network
// request. Everything else stubs the transport, which proves the client's
// logic but cannot prove that the client and the server actually agree — the
// wire format, the headers, the error envelope and the Android cleartext
// policy are all untested by a fake.
//
// HOW TO RUN
//   1. in `server/`: `npx wrangler dev --port 8787 --ip 0.0.0.0`
//      with `.dev.vars` carrying an EMPTY `ANTHROPIC_API_KEY`;
//   2. boot the emulator: `flutter emulators --launch Pixel_8`;
//   3. `flutter test integration_test/link_check_live_worker_test.dart \
//         -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8787`
//
// `10.0.2.2` is the Android emulator's alias for the host machine's loopback.
// Cleartext to it is permitted only by the DEBUG-only network security config
// in `android/app/src/debug/` — release builds remain HTTPS-only.
//
// It is SKIPPED when `API_BASE_URL` is not supplied, so a plain
// `flutter test integration_test` run does not fail for want of a server.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/core/env/env.dart';
import 'package:phishguard/data/analysis/install_token.dart';
import 'package:phishguard/data/connectivity/connectivity_service.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_he.dart';

import '../test/support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final AppLocalizations l10n = AppLocalizationsHe();

  // A fresh token per run, so a re-run never starts inside the previous run's
  // rate-limit window.
  final installToken =
      'live${DateTime.now().microsecondsSinceEpoch}'.padRight(40, 'x');

  /// Launches the app with the REAL api client — only the install token and
  /// connectivity are stubbed, and neither touches the network.
  Future<void> launch(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          // NOT overridden: urlCheckApiProvider. That is the point.
          installTokenProvider.overrideWith((ref) async => installToken),
          connectivityServiceProvider
              .overrideWithValue(FakeConnectivityService()),
        ],
        child: PhishGuardApp(router: createAppRouter()),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('against the local Worker with no AI key', () {
    testWidgets('a deceptive subdomain is checked end to end', (tester) async {
      await launch(tester);
      await tapScrolled(tester, find.text(l10n.homeCheckLinkAction));

      // A path and a query token, so the privacy claim is exercised for real.
      await tester.enterText(
        find.byType(TextField),
        'https://bankleumi.co.il.evil.ru/login?token=LIVE_SECRET_42',
      );
      await tester.pumpAndSettle();
      await tapScrolled(tester, find.text(l10n.linkConsentConfirmAction));

      // The request really went out and really came back. Generous because
      // this is a real socket, not a Future.value.
      await tester.pumpAndSettle(const Duration(seconds: 10));

      // The real engine identified the registered domain.
      expect(find.text(l10n.linkResultDomainHeading), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is Text && (w.data ?? '').contains('evil.ru'),
        ),
        findsWidgets,
        reason: 'the live Worker did not report the registrable domain',
      );

      // The real finding, localised from its code.
      expect(find.text(he.evidenceEmbeddedDomainInSubdomain), findsOneWidget);

      // No verdict, and the standing notice is present.
      expect(find.text(l10n.linkResultNotVerdictNotice), findsOneWidget);

      // Nothing on screen echoes the query token.
      final rendered = tester
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data ?? '')
          .join(' ');
      expect(
        rendered.contains('LIVE_SECRET_42'),
        isFalse,
        reason: 'the query token was echoed back to the screen',
      );
      expect(rendered.contains('token='), isFalse);
    });

    testWidgets('text with no usable URL comes back as such', (tester) async {
      await launch(tester);
      await tapScrolled(tester, find.text(l10n.homeCheckLinkAction));
      await tester.enterText(find.byType(TextField), 'אין כאן קישור בכלל');
      await tester.pumpAndSettle();
      await tapScrolled(tester, find.text(l10n.linkConsentConfirmAction));
      await tester.pumpAndSettle(const Duration(seconds: 10));

      expect(find.text(l10n.linkResultNoUrlTitle), findsOneWidget);
    });

    testWidgets('a Unicode homograph survives the round trip', (tester) async {
      // The one finding that depends on the RUNTIME's IDNA rather than on our
      // code. If the client, the transport or workerd disagreed about
      // encoding, this is where it would show.
      await launch(tester);
      await tapScrolled(tester, find.text(l10n.homeCheckLinkAction));

      // Built from code points rather than a source literal, so no editor,
      // terminal or file encoding can mangle it on the way to the device.
      final homograph =
          'https://${String.fromCharCodes(<int>[
            0x0430, 0x0440, 0x0440, 0x04cf, 0x0435,
          ])}.com/login';
      await tester.enterText(find.byType(TextField), homograph);
      await tester.pumpAndSettle();

      // Confirm the field really holds what we think before sending: if
      // `enterText` mangled the non-ASCII input, that is the finding, and it
      // should be reported as such rather than as an IDNA failure.
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(
        field.controller?.text,
        homograph,
        reason: 'enterText did not deliver the Unicode host to the field',
      );

      await tapScrolled(tester, find.text(l10n.linkConsentConfirmAction));
      await tester.pumpAndSettle(const Duration(seconds: 10));

      // Prove we actually navigated before asserting on content — a missed
      // tap would otherwise look identical to a bad server response.
      expect(
        find.text(l10n.linkResultNotVerdictNotice),
        findsOneWidget,
        reason: 'never reached the findings screen; the send did not happen',
      );

      final rendered = tester
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data ?? '')
          .where((t) => t.isNotEmpty)
          .join(' | ');
      expect(
        rendered.contains('xn--80ak6aa92e.com'),
        isTrue,
        reason: 'IDNA did not survive the client → Worker round trip. '
            'On screen: $rendered',
      );
      expect(find.text(he.evidencePunycodeHost), findsOneWidget);
    });

    testWidgets('a shortened link reports an unseeable destination',
        (tester) async {
      await launch(tester);
      await tapScrolled(tester, find.text(l10n.homeCheckLinkAction));
      await tester.enterText(find.byType(TextField), 'https://bit.ly/3xYzAbC');
      await tester.pumpAndSettle();
      await tapScrolled(tester, find.text(l10n.linkConsentConfirmAction));
      await tester.pumpAndSettle(const Duration(seconds: 10));

      expect(find.text(he.evidenceDestinationNotVisible), findsOneWidget);
      // And it is NOT presented as needing attention.
      expect(find.text(l10n.linkResultAttentionHeading), findsNothing);
    });
  },
      skip: !Env.isConfigured
          ? 'Needs --dart-define=API_BASE_URL and a running local Worker'
          : null);
}
