// T084: the user's text survives the app going to background and back,
// within one process lifetime.
//
// This is the recovery half of FR-010/FR-015: someone checking a suspicious
// SMS will switch to their messages app to copy more of it, and must not come
// back to an empty field. It is equally a PRIVACY boundary — the text is kept
// in session memory only and is never written to disk, so it survives a
// background/foreground cycle but NOT process death (Constitution VI,
// `data-model.md` §1.1 "Never serialised to disk in this slice").

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/analysis/pasted_message.dart';
import 'package:phishguard/features/input/input_controller.dart';

import '../support/harness.dart';

void main() {
  const typed = 'דחוף! אמתו את פרטי התשלום בקישור המצורף.';

  /// Drives the app through a full background → foreground cycle.
  ///
  /// Every intermediate state is included because Flutter asserts that
  /// transitions are legal: Android goes `resumed → inactive → hidden →
  /// paused` on the way out and reverses it on the way back. Jumping straight
  /// to `paused` trips an assertion in the framework, not in our code.
  Future<void> pumpLifecycle(
    WidgetTester tester,
    List<AppLifecycleState> states,
  ) async {
    for (final state in states) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  /// Backgrounds the app and brings it back.
  Future<void> backgroundAndReturn(WidgetTester tester) => pumpLifecycle(
        tester,
        const <AppLifecycleState>[
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ],
      );

  testWidgets('the input text survives paused → resumed', (tester) async {
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(),
      initialLocation: '/input',
    );

    await tester.enterText(find.byType(TextField), typed);
    await tester.pumpAndSettle();

    await backgroundAndReturn(tester);

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      typed,
      reason: 'the field must not be cleared by a background cycle',
    );
  });

  testWidgets('the controller state is unchanged across the cycle',
      (tester) async {
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(),
      initialLocation: '/input',
    );
    await tester.enterText(find.byType(TextField), typed);
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(TextField)),
    );
    final before = container.read(inputControllerProvider);

    await backgroundAndReturn(tester);

    final after = container.read(inputControllerProvider);
    expect(after.text, before.text);
    expect(after.createdAt, before.createdAt);
    expect(after.lastEditedAt, before.lastEditedAt);
    expect(
      identical(after, before),
      isTrue,
      reason: 'a lifecycle change must not rebuild the session message',
    );
  });

  testWidgets('the primary action is still enabled after returning',
      (tester) async {
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(),
      initialLocation: '/input',
    );
    await tester.enterText(find.byType(TextField), typed);
    await tester.pumpAndSettle();

    await backgroundAndReturn(tester);

    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, he.inputContinueAction),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('an edit made at the consent step survives the cycle',
      (tester) async {
    const edited = 'אמתו את הפנייה בערוץ רשמי';
    final api = FakeAnalysisApi();
    final router = await pumpApp(
      tester,
      overrides: offlineSafeOverrides(api: api),
      initialLocation: '/input',
    );

    await tester.enterText(find.byType(TextField), typed);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, he.inputContinueAction));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/consent');

    await tester.enterText(find.byType(TextField), edited);
    await tester.pumpAndSettle();

    await backgroundAndReturn(tester);

    // Still on the consent step, still holding the edit, still nothing sent.
    expect(currentPath(router), '/consent');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      edited,
    );
    expect(api.sentBodies, isEmpty);
  });

  testWidgets('backgrounding does not transmit anything', (tester) async {
    // A lifecycle event must never be mistaken for consent.
    final api = FakeAnalysisApi();
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(api: api),
      initialLocation: '/input',
    );
    await tester.enterText(find.byType(TextField), typed);
    await tester.pumpAndSettle();

    await backgroundAndReturn(tester);

    expect(api.sentBodies, isEmpty);
  });

  testWidgets('a detached lifecycle event does not resurrect text',
      (tester) async {
    // `detached` models process teardown. A FRESH controller (new process)
    // must start empty — the text was never persisted to disk.
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(),
      initialLocation: '/input',
    );
    await tester.enterText(find.byType(TextField), typed);
    await tester.pumpAndSettle();

    // `detached` is only reachable from `paused`.
    await pumpLifecycle(tester, const <AppLifecycleState>[
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.detached,
    ]);

    // Simulate a new process: a new container reads a new session.
    final fresh = ProviderContainer(overrides: offlineSafeOverrides());
    addTearDown(fresh.dispose);
    expect(
      fresh.read(inputControllerProvider).text,
      isEmpty,
      reason: 'session text must not be restored from disk after process death',
    );
  });

  test('a fresh PastedMessage starts empty and non-submittable', () {
    // The session model itself carries no persistence hook.
    final message = PastedMessage.empty();
    expect(message.text, isEmpty);
    expect(message.isSubmittable, isFalse);
    expect(message.problem, PastedMessageProblem.empty);
  });
}
