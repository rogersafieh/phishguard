/// FR-31 (PRD Amendment 009): the scam quiz's progress, in memory only.
///
/// The provider is auto-disposed, so leaving the quiz forgets it: no answer or
/// score is ever stored (Amendment 009 rule B.1, spec FR-007).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/domain/quiz/quiz_bank.dart';
import 'package:phishguard/domain/quiz/quiz_question.dart';

/// Where the user is in the quiz.
class QuizState {
  /// Creates a state at question [index] with the [answers] given so far.
  const QuizState({
    required this.questions,
    this.index = 0,
    this.answers = const <bool>[],
    this.finished = false,
  });

  /// The questions being asked.
  final List<QuizQuestion> questions;

  /// The question on screen.
  final int index;

  /// The user's answers so far: `true` means they said "scam".
  final List<bool> answers;

  /// Whether the score screen is showing.
  final bool finished;

  /// The question on screen.
  QuizQuestion get current => questions[index];

  /// Whether the question on screen has been answered.
  bool get answered => answers.length > index;

  /// Whether the answer to the question on screen was right.
  bool get lastAnswerCorrect => answered && answers[index] == current.isScam;

  /// Whether the question on screen is the last one.
  bool get isLast => index == questions.length - 1;

  /// How many answers were right.
  int get score {
    var right = 0;
    for (var i = 0; i < answers.length; i++) {
      if (answers[i] == questions[i].isScam) {
        right++;
      }
    }
    return right;
  }

  QuizState _copyWith({int? index, List<bool>? answers, bool? finished}) =>
      QuizState(
        questions: questions,
        index: index ?? this.index,
        answers: answers ?? this.answers,
        finished: finished ?? this.finished,
      );
}

/// The questions the quiz asks. Overridable in tests.
final Provider<List<QuizQuestion>> quizQuestionsProvider =
    Provider<List<QuizQuestion>>((ref) => kQuizQuestions);

/// The quiz progress. Forgotten as soon as no screen shows it.
final NotifierProvider<QuizController, QuizState> quizControllerProvider =
    NotifierProvider.autoDispose<QuizController, QuizState>(QuizController.new);

/// Moves the quiz forward.
class QuizController extends Notifier<QuizState> {
  @override
  QuizState build() => QuizState(questions: ref.watch(quizQuestionsProvider));

  /// Records the answer to the question on screen. [saysScam] is `true` when
  /// the user chose "scam". A second answer to the same question is ignored.
  void answer({required bool saysScam}) {
    if (state.answered || state.finished) {
      return;
    }
    state = state._copyWith(answers: <bool>[...state.answers, saysScam]);
  }

  /// Goes to the next question, or to the score after the last one.
  void next() {
    if (!state.answered || state.finished) {
      return;
    }
    state = state.isLast
        ? state._copyWith(finished: true)
        : state._copyWith(index: state.index + 1);
  }

  /// Starts again from the first question, with no answers.
  void restart() {
    state = QuizState(questions: state.questions);
  }
}
