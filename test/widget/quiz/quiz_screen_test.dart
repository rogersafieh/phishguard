// Feature 013 (FR-31), T011: the quiz screen.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/quiz/quiz_bank.dart';
import 'package:phishguard/features/quiz/quiz_screen.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';

import '../../support/harness.dart';

void main() {
  final first = kQuizQuestions.first;
  final total = kQuizQuestions.length;

  Future<void> answerAll(WidgetTester tester, {required bool right}) async {
    for (final q in kQuizQuestions) {
      final saysScam = right ? q.isScam : !q.isScam;
      await tester.tap(
        find.byKey(Key(saysScam ? 'quiz-answer-scam' : 'quiz-answer-legit')),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('quiz-next')));
      await tester.tap(find.byKey(const Key('quiz-next')));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('shows question 1, the invented example and both answers', (
    tester,
  ) async {
    await pumpScreen(tester, const QuizScreen());

    expect(find.text(he.quizProgress(1, total)), findsOneWidget);
    expect(find.text(he.quizExampleLabel), findsOneWidget);
    expect(find.byKey(Key('quiz-message-${first.id}')), findsOneWidget);
    expect(find.byKey(const Key('quiz-answer-scam')), findsOneWidget);
    expect(find.byKey(const Key('quiz-answer-legit')), findsOneWidget);
    expect(find.byKey(const Key('quiz-feedback')), findsNothing);
  });

  testWidgets('a right answer says so, with the explanation and the signs', (
    tester,
  ) async {
    await pumpScreen(tester, const QuizScreen());
    await tester.tap(
      find.byKey(Key(first.isScam ? 'quiz-answer-scam' : 'quiz-answer-legit')),
    );
    await tester.pumpAndSettle();

    expect(find.text(he.quizCorrect), findsOneWidget);
    expect(find.text(first.explanation.he), findsOneWidget);
    expect(find.text(first.signs.first.he), findsOneWidget);
    expect(find.byKey(const Key('quiz-answer-scam')), findsNothing);
  });

  testWidgets('a wrong answer says so and gives the correct answer', (
    tester,
  ) async {
    await pumpScreen(tester, const QuizScreen());
    await tester.tap(
      find.byKey(Key(first.isScam ? 'quiz-answer-legit' : 'quiz-answer-scam')),
    );
    await tester.pumpAndSettle();

    expect(find.text(he.quizWrong), findsOneWidget);
    expect(
      find.text(first.isScam ? he.quizWasScam : he.quizWasLegit),
      findsOneWidget,
    );
  });

  testWidgets('next moves to question 2', (tester) async {
    await pumpScreen(tester, const QuizScreen());
    await tester.tap(find.byKey(const Key('quiz-answer-scam')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('quiz-next')));
    await tester.tap(find.byKey(const Key('quiz-next')));
    await tester.pumpAndSettle();

    expect(find.text(he.quizProgress(2, total)), findsOneWidget);
    expect(
      find.byKey(Key('quiz-message-${kQuizQuestions[1].id}')),
      findsOneWidget,
    );
  });

  testWidgets('all right gives the full score, and try again restarts', (
    tester,
  ) async {
    await pumpScreen(tester, const QuizScreen());
    await answerAll(tester, right: true);

    expect(find.text(he.quizScore(total, total)), findsOneWidget);
    expect(find.text(he.quizScoreExcellent), findsOneWidget);
    expect(find.text(he.quizScoreLimit), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('quiz-try-again')));
    await tester.tap(find.byKey(const Key('quiz-try-again')));
    await tester.pumpAndSettle();
    expect(find.text(he.quizProgress(1, total)), findsOneWidget);
  });

  testWidgets('all wrong gives zero and the keep-practising line', (
    tester,
  ) async {
    await pumpScreen(tester, const QuizScreen());
    await answerAll(tester, right: false);

    expect(find.text(he.quizScore(0, total)), findsOneWidget);
    expect(find.text(he.quizScoreKeepGoing), findsOneWidget);
  });

  testWidgets('works in English, left to right', (tester) async {
    final en = AppLocalizationsEn();
    await pumpScreen(tester, const QuizScreen(), locale: const Locale('en'));

    expect(find.text(en.quizTitle), findsOneWidget);
    final element = tester.element(find.byKey(const Key('quiz-answer-scam')));
    expect(Directionality.of(element), TextDirection.ltr);
  });

  testWidgets('the example address is plain text, never a link', (
    tester,
  ) async {
    await pumpScreen(tester, const QuizScreen());
    final message = find.byKey(Key('quiz-message-${first.id}'));
    expect(
      find.descendant(of: message, matching: find.byType(InkWell)),
      findsNothing,
    );
    expect(
      find.ancestor(of: message, matching: find.byType(GestureDetector)),
      findsNothing,
    );
  });

  testWidgets('meets the accessibility guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpScreen(tester, const QuizScreen());
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await tester.tap(find.byKey(const Key('quiz-answer-scam')));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('200% text: nothing overflows', (tester) async {
    await pumpScreen(
      tester,
      const QuizScreen(),
      textScaler: const TextScaler.linear(2),
    );
    await tester.ensureVisible(find.byKey(const Key('quiz-answer-scam')));
    await tester.tap(find.byKey(const Key('quiz-answer-scam')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
