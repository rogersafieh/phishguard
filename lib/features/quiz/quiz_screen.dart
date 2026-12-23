/// S08, the scam quiz (FR-31, PRD Amendment 009).
///
/// Shows one invented example message at a time. The user answers "scam" or
/// "legitimate" and at once sees whether they were right, why, and the signs
/// to notice. After the last question it shows the score. Offline, and nothing
/// is stored: the progress provider is auto-disposed.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/ui/content_direction.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/features/quiz/quiz_controller.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The quiz screen.
class QuizScreen extends ConsumerStatefulWidget {
  /// Creates the [QuizScreen].
  const QuizScreen({super.key});

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  final ScrollController _scroll = ScrollController();
  final GlobalKey _feedbackKey = GlobalKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _answer({required bool saysScam}) {
    ref.read(quizControllerProvider.notifier).answer(saysScam: saysScam);
    // On a phone the feedback is below the message: bring it into view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _feedbackKey.currentContext;
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 250),
        );
      }
    });
  }

  void _next() {
    ref.read(quizControllerProvider.notifier).next();
    if (_scroll.hasClients) {
      _scroll.jumpTo(0);
    }
  }

  void _restart() {
    ref.read(quizControllerProvider.notifier).restart();
    if (_scroll.hasClients) {
      _scroll.jumpTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(quizControllerProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.quizTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          controller: _scroll,
          padding: kPagePadding,
          child: state.finished
              ? _ScoreView(
                  state: state,
                  onTryAgain: _restart,
                  onHome: () => context.go('/home'),
                )
              : _QuestionView(
                  state: state,
                  feedbackKey: _feedbackKey,
                  onAnswer: _answer,
                  onNext: _next,
                ),
        ),
      ),
    );
  }
}

class _QuestionView extends StatelessWidget {
  const _QuestionView({
    required this.state,
    required this.feedbackKey,
    required this.onAnswer,
    required this.onNext,
  });

  final QuizState state;
  final GlobalKey feedbackKey;
  final void Function({required bool saysScam}) onAnswer;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final question = state.current;
    final message = question.message.of(language);
    final total = state.questions.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          l10n.quizProgress(state.index + 1, total),
          key: const Key('quiz-progress'),
          style: theme.textTheme.labelLarge,
        ),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: LinearProgressIndicator(value: (state.index + 1) / total),
        ),
        const SizedBox(height: 20),
        Text(
          l10n.quizExampleLabel,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          // Content, not interface: it keeps its own direction, and its
          // address is isolated and stays plain text (NFR-13, NFR-14).
          child: Text(
            isolateForDisplay(message),
            key: Key('quiz-message-${question.id}'),
            textDirection: contentDirection(
              message,
              Directionality.of(context),
            ),
            style: theme.textTheme.bodyLarge,
          ),
        ),
        const SizedBox(height: 20),
        if (!state.answered) ...<Widget>[
          Text(l10n.quizPrompt, style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          AppSecondaryButton(
            key: const Key('quiz-answer-scam'),
            label: l10n.quizAnswerScam,
            icon: Icons.gpp_bad_outlined,
            onPressed: () => onAnswer(saysScam: true),
          ),
          const SizedBox(height: 12),
          AppSecondaryButton(
            key: const Key('quiz-answer-legit'),
            label: l10n.quizAnswerLegit,
            icon: Icons.verified_outlined,
            onPressed: () => onAnswer(saysScam: false),
          ),
        ] else
          _Feedback(key: feedbackKey, state: state, onNext: onNext),
      ],
    );
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback({required this.state, required this.onNext, super.key});

  final QuizState state;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final question = state.current;
    final correct = state.lastAnswerCorrect;
    final scheme = theme.colorScheme;
    final background = correct
        ? scheme.secondaryContainer
        : scheme.errorContainer;
    final foreground = correct
        ? scheme.onSecondaryContainer
        : scheme.onErrorContainer;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          liveRegion: true,
          container: true,
          child: Container(
            key: const Key('quiz-feedback'),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    ExcludeSemantics(
                      child: Icon(
                        correct
                            ? Icons.check_circle_outline
                            : Icons.highlight_off,
                        color: foreground,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        correct ? l10n.quizCorrect : l10n.quizWrong,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  question.isScam ? l10n.quizWasScam : l10n.quizWasLegit,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: foreground,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  question.explanation.of(language),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: foreground,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        AppSection(
          heading: l10n.quizSignsHeading,
          children: <Widget>[
            AppBulletList(
              icon: Icons.search,
              items: <String>[
                for (final sign in question.signs) sign.of(language),
              ],
            ),
          ],
        ),
        AppPrimaryButton(
          key: const Key('quiz-next'),
          label: state.isLast ? l10n.quizSeeScore : l10n.quizNext,
          icon: state.isLast
              ? Icons.emoji_events_outlined
              : Icons.arrow_forward,
          onPressed: onNext,
        ),
      ],
    );
  }
}

class _ScoreView extends StatelessWidget {
  const _ScoreView({
    required this.state,
    required this.onTryAgain,
    required this.onHome,
  });

  final QuizState state;
  final VoidCallback onTryAgain;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final total = state.questions.length;
    final score = state.score;
    final band = score == total
        ? l10n.quizScoreExcellent
        : score >= (total * 0.7).ceil()
        ? l10n.quizScoreGood
        : l10n.quizScoreKeepGoing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(l10n.quizScoreTitle, style: theme.textTheme.titleLarge),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.quizScore(score, total),
          key: const Key('quiz-score'),
          style: theme.textTheme.displaySmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 8),
        Text(band, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 20),
        AppNotice(message: l10n.quizScoreLimit),
        const SizedBox(height: 8),
        AppPrimaryButton(
          key: const Key('quiz-try-again'),
          label: l10n.quizTryAgain,
          icon: Icons.refresh,
          onPressed: onTryAgain,
        ),
        const SizedBox(height: 12),
        AppSecondaryButton(
          key: const Key('quiz-back-home'),
          label: l10n.quizBackHome,
          icon: Icons.home_outlined,
          onPressed: onHome,
        ),
      ],
    );
  }
}
