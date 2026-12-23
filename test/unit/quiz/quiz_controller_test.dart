// Feature 013 (FR-31), T007: quiz progress and score, in memory only.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/learn/localized_text.dart';
import 'package:phishguard/domain/quiz/quiz_question.dart';
import 'package:phishguard/features/quiz/quiz_controller.dart';

const LocalizedText _t = LocalizedText(he: 'טקסט', en: 'text');

QuizQuestion _q(String id, {required bool isScam}) => QuizQuestion(
  id: id,
  message: _t,
  isScam: isScam,
  explanation: _t,
  signs: const <LocalizedText>[_t],
);

void main() {
  late ProviderContainer container;
  late ProviderSubscription<QuizState> sub;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        quizQuestionsProvider.overrideWithValue(<QuizQuestion>[
          _q('a', isScam: true),
          _q('b', isScam: false),
          _q('c', isScam: true),
        ]),
      ],
    );
    // Keep the auto-disposed provider alive for the test.
    sub = container.listen(quizControllerProvider, (_, _) {});
  });

  tearDown(() {
    sub.close();
    container.dispose();
  });

  QuizController controller() =>
      container.read(quizControllerProvider.notifier);
  QuizState state() => container.read(quizControllerProvider);

  test('starts at the first question, unanswered', () {
    expect(state().index, 0);
    expect(state().answered, isFalse);
    expect(state().finished, isFalse);
  });

  test('records an answer and says whether it was right', () {
    controller().answer(saysScam: true);
    expect(state().answered, isTrue);
    expect(state().lastAnswerCorrect, isTrue);
  });

  test('a second answer to the same question is ignored', () {
    controller().answer(saysScam: false);
    controller().answer(saysScam: true);
    expect(state().answers, <bool>[false]);
    expect(state().lastAnswerCorrect, isFalse);
  });

  test('next does nothing until the question is answered', () {
    controller().next();
    expect(state().index, 0);
  });

  test('goes through every question to the score', () {
    controller()
      ..answer(saysScam: true) // right
      ..next()
      ..answer(saysScam: true) // wrong
      ..next()
      ..answer(saysScam: true); // right
    expect(state().isLast, isTrue);
    controller().next();
    expect(state().finished, isTrue);
    expect(state().score, 2);
  });

  test('restart clears the answers', () {
    controller()
      ..answer(saysScam: true)
      ..next()
      ..restart();
    expect(state().index, 0);
    expect(state().answers, isEmpty);
    expect(state().finished, isFalse);
  });

  test('nothing survives once no one listens (auto-dispose)', () async {
    controller().answer(saysScam: true);
    sub.close();
    await container.pump();
    sub = container.listen(quizControllerProvider, (_, _) {});
    expect(state().answers, isEmpty);
  });
}
