/// FR-31 (PRD Amendment 009): one question of the scam quiz.
library;

import 'package:phishguard/domain/learn/localized_text.dart';

/// An invented example message, and the key to judging it.
class QuizQuestion {
  /// Creates a question.
  const QuizQuestion({
    required this.id,
    required this.message,
    required this.isScam,
    required this.explanation,
    required this.signs,
  });

  /// A stable identifier, used by tests and widget keys.
  final String id;

  /// The example message, as the user would receive it. Invented.
  final LocalizedText message;

  /// Whether the message is a scam.
  final bool isScam;

  /// Why it is, or is not, a scam: shown after the answer.
  final LocalizedText explanation;

  /// The signs worth noticing in this message.
  final List<LocalizedText> signs;
}
