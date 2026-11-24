// T430: the link-check paste screen and its consent gate (FR-24, FR-04).
//
// The assertions that matter most are negative: `api.sentBodies` being EMPTY
// is how a test proves nothing left the device. KPI-6 ("zero sends without
// consent") is measured over scenarios like these.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/features/linkcheck/link_input_screen.dart';

import '../support/harness.dart';

const String kSuspiciousLink = 'https://bankleumi.co.il.evil.ru/login';

void main() {
  group('nothing is transmitted without an explicit confirmation', () {
    testWidgets('typing a link sends nothing', (tester) async {
      final api = FakeUrlCheckApi();
      await pumpScreen(
        tester,
        const LinkInputScreen(),
        overrides: linkCheckOverrides(api: api),
      );

      await tester.enterText(find.byType(TextField), kSuspiciousLink);
      await tester.pumpAndSettle();

      expect(api.sentBodies, isEmpty, reason: 'typing must not transmit');
    });

    testWidgets('opening the screen sends nothing', (tester) async {
      final api = FakeUrlCheckApi();
      await pumpScreen(
        tester,
        const LinkInputScreen(),
        overrides: linkCheckOverrides(api: api),
      );
      expect(api.sentBodies, isEmpty);
    });

    testWidgets('the confirm action is disabled while the field is empty',
        (tester) async {
      await pumpScreen(
        tester,
        const LinkInputScreen(),
        overrides: linkCheckOverrides(),
      );
      final button = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text(he.linkConsentConfirmAction),
          matching: find.byType(FilledButton),
        ),
      );
      expect(
        button.onPressed,
        isNull,
        reason: 'empty input must not be sendable',
      );
    });

    testWidgets('whitespace-only input cannot be sent', (tester) async {
      final api = FakeUrlCheckApi();
      await pumpScreen(
        tester,
        const LinkInputScreen(),
        overrides: linkCheckOverrides(api: api),
      );
      await tester.enterText(find.byType(TextField), '    \n  ');
      await tester.pumpAndSettle();

      expect(find.text(he.linkInputErrorEmpty), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text(he.linkConsentConfirmAction),
          matching: find.byType(FilledButton),
        ),
      );
      expect(button.onPressed, isNull);
      expect(api.sentBodies, isEmpty);
    });

    testWidgets('over-long input cannot be sent', (tester) async {
      final api = FakeUrlCheckApi();
      await pumpScreen(
        tester,
        const LinkInputScreen(),
        overrides: linkCheckOverrides(api: api),
      );
      await tester.enterText(find.byType(TextField), 'a' * 2049);
      await tester.pumpAndSettle();

      expect(find.text(he.linkInputErrorTooLong(2048)), findsOneWidget);
      expect(api.sentBodies, isEmpty);
    });

    testWidgets('offline blocks confirmation and queues nothing',
        (tester) async {
      final api = FakeUrlCheckApi();
      await pumpScreen(
        tester,
        const LinkInputScreen(),
        overrides: linkCheckOverrides(api: api, online: false),
      );
      await tester.enterText(find.byType(TextField), kSuspiciousLink);
      await tester.pumpAndSettle();

      expect(find.text(he.offlineConfirmBlocked), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text(he.linkConsentConfirmAction),
          matching: find.byType(FilledButton),
        ),
      );
      expect(button.onPressed, isNull);
      expect(api.sentBodies, isEmpty);
    });
  });

  group('confirming sends exactly what the user saw', () {
    // These drive the real router: confirming navigates to the result route,
    // so a screen pumped without one would throw before the assertion.

    testWidgets('sends the field value, once', (tester) async {
      final api = FakeUrlCheckApi();
      final router = await pumpApp(
        tester,
        overrides: linkCheckOverrides(api: api),
        initialLocation: '/link',
      );
      await tester.enterText(find.byType(TextField), kSuspiciousLink);
      await tester.pumpAndSettle();
      await tapScrolled(tester, find.text(he.linkConsentConfirmAction));

      expect(api.sentTexts, <String>[kSuspiciousLink]);
      expect(currentPath(router), '/link/result');
    });

    testWidgets('sends an edited value, not the original', (tester) async {
      // The preview is the source of truth: whatever is in the field at the
      // moment of the tap is what goes.
      final api = FakeUrlCheckApi();
      await pumpApp(
        tester,
        overrides: linkCheckOverrides(api: api),
        initialLocation: '/link',
      );
      await tester.enterText(find.byType(TextField), kSuspiciousLink);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'https://example.com/');
      await tester.pumpAndSettle();
      await tapScrolled(tester, find.text(he.linkConsentConfirmAction));

      expect(api.sentTexts, <String>['https://example.com/']);
    });

    testWidgets('carries a fresh UUID requestId and the client version',
        (tester) async {
      final api = FakeUrlCheckApi();
      await pumpApp(
        tester,
        overrides: linkCheckOverrides(api: api),
        initialLocation: '/link',
      );
      await tester.enterText(find.byType(TextField), kSuspiciousLink);
      await tester.pumpAndSettle();
      await tapScrolled(tester, find.text(he.linkConsentConfirmAction));

      final body = api.sentBodies.single;
      expect(
        body['requestId'],
        matches(
          RegExp(
            '^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-'
            r'[0-9a-f]{12}$',
          ),
        ),
      );
      expect(body['clientVersion'], isNotNull);
      // Nothing else: the server schema is strict.
      expect(body.keys.toSet(), <String>{'requestId', 'text', 'clientVersion'});
    });
  });

  group('the consent block discloses what a user cannot guess', () {
    testWidgets('warns that the path and parameters are sent too',
        (tester) async {
      // THE disclosure for this flow (requirement 6): a URL's path and query
      // can carry a reset token or a one-time code, and they are transmitted.
      await pumpScreen(
        tester,
        const LinkInputScreen(),
        overrides: linkCheckOverrides(),
      );
      expect(find.text(he.linkConsentTokenWarning), findsOneWidget);
    });

    testWidgets('names the destination service', (tester) async {
      await pumpScreen(
        tester,
        const LinkInputScreen(),
        overrides: linkCheckOverrides(),
      );
      expect(find.text(he.linkConsentServiceTarget), findsOneWidget);
    });

    testWidgets('states the three things the server will not do',
        (tester) async {
      await pumpScreen(
        tester,
        const LinkInputScreen(),
        overrides: linkCheckOverrides(),
      );
      // No opening the link, no DNS, no external scanning service.
      expect(find.text(he.linkConsentNoExternal), findsOneWidget);
      expect(find.text(he.linkConsentNoStorage), findsOneWidget);
      expect(find.text(he.linkConsentNoAiNotice), findsOneWidget);
    });

    testWidgets('shows the exact text that will be sent', (tester) async {
      await pumpScreen(
        tester,
        const LinkInputScreen(),
        overrides: linkCheckOverrides(),
      );
      await tester.enterText(find.byType(TextField), kSuspiciousLink);
      await tester.pumpAndSettle();

      // The preview echoes the value — inside a bidi isolate, so the match is
      // on the substring rather than the exact string.
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              (widget.data ?? '').contains(kSuspiciousLink) &&
              widget.style?.fontFamily == 'monospace',
        ),
        findsWidgets,
      );
    });

    testWidgets('says nothing has been sent yet', (tester) async {
      await pumpScreen(
        tester,
        const LinkInputScreen(),
        overrides: linkCheckOverrides(),
      );
      expect(find.text(he.linkConsentNothingSentYetNotice), findsOneWidget);
    });
  });

  group('the screen renders no clickable link', () {
    testWidgets('the preview has no gesture recogniser or tap target',
        (tester) async {
      await pumpScreen(
        tester,
        const LinkInputScreen(),
        overrides: linkCheckOverrides(),
      );
      await tester.enterText(find.byType(TextField), kSuspiciousLink);
      await tester.pumpAndSettle();

      // No RichText span in the tree carries a recogniser (NFR-13).
      final richTexts = tester.widgetList<RichText>(find.byType(RichText));
      for (final rich in richTexts) {
        rich.text.visitChildren((span) {
          if (span is TextSpan) {
            expect(
              span.recognizer,
              isNull,
              reason: 'a span carries a tap recogniser',
            );
          }
          return true;
        });
      }
    });
  });
}
