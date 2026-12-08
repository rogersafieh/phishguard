/// Check a screenshot (FR-03, FR-05, PRD Amendment 008).
///
/// Choose a picture (or receive one shared from another app), ask for its
/// text, check the text against the picture, then hand it to the ordinary
/// input screen (S02), and from there to the ordinary consent step (FR-04).
///
/// Guarantees:
///  - **Nothing leaves the phone from here.** Reading runs on the device; this
///    screen never calls the analysis service. Only the consent step sends,
///    and it sends text, never the picture.
///  - **Reading starts only from the "read the text" tap**, never from
///    choosing or receiving a picture.
///  - **The text is shown as read, never as verified.** A notice says it may
///    be wrong; uncertain words carry a wavy underline (a shape, not just a
///    colour) and are listed; link-like tokens are listed exactly as read,
///    inert, with a warning about look-alike characters. Nothing is corrected.
///  - **Arabic** is read, and the screen says the AI check does not examine
///    it (Constitution V).
///  - **The picture is kept in memory only** and dropped when the flow ends
///    (screenshot_session.dart).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/ui/content_direction.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/domain/ocr/ocr_reading.dart';
import 'package:phishguard/features/input/input_controller.dart';
import 'package:phishguard/features/screenshot/screenshot_session.dart';
import 'package:phishguard/features/sharing/shared_text_origin.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The screenshot screen.
class ScreenshotScreen extends ConsumerWidget {
  /// Creates the [ScreenshotScreen].
  const ScreenshotScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(screenshotSessionProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.screenshotTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: kPagePadding,
          child: switch (state) {
            ScreenshotIdle() => const _ChooseView(),
            ScreenshotChosen(:final picture) => _ChosenView(picture: picture),
            ScreenshotReading(:final picture) => _ReadingView(picture: picture),
            ScreenshotRead(:final picture, :final reading) => _ReviewView(
              picture: picture,
              reading: reading,
            ),
            ScreenshotFailed(:final problem, :final picture) => _ProblemView(
              problem: problem,
              picture: picture,
            ),
          },
        ),
      ),
    );
  }
}

// --- choosing ----------------------------------------------------------------

class _ChooseView extends ConsumerWidget {
  const _ChooseView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(l10n.screenshotIntro, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 16),
        const _LanguageChoice(),
        const SizedBox(height: 16),
        AppNotice(
          key: const Key('screenshot-privacy'),
          message: l10n.screenshotPrivacyNotice,
          icon: Icons.lock_outline,
        ),
        AppPrimaryButton(
          key: const Key('screenshot-choose'),
          label: l10n.screenshotChooseAction,
          icon: Icons.photo_library_outlined,
          onPressed: () =>
              unawaited(ref.read(screenshotSessionProvider.notifier).pick()),
        ),
        const SizedBox(height: 12),
        const _TypeInsteadButton(),
      ],
    );
  }
}

class _ChosenView extends ConsumerWidget {
  const _ChosenView({required this.picture});

  final ScreenshotPicture picture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.read(screenshotSessionProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _Preview(picture: picture),
        const SizedBox(height: 16),
        const _LanguageChoice(),
        const SizedBox(height: 16),
        AppNotice(
          key: const Key('screenshot-privacy'),
          message: l10n.screenshotPrivacyNotice,
          icon: Icons.lock_outline,
        ),
        AppPrimaryButton(
          key: const Key('screenshot-read'),
          label: l10n.screenshotReadAction,
          icon: Icons.document_scanner_outlined,
          onPressed: () => unawaited(session.read()),
        ),
        const SizedBox(height: 12),
        AppSecondaryButton(
          key: const Key('screenshot-choose-another'),
          label: l10n.screenshotChooseAnotherAction,
          icon: Icons.photo_library_outlined,
          onPressed: () => unawaited(session.pick()),
        ),
        const SizedBox(height: 12),
        const _TypeInsteadButton(),
      ],
    );
  }
}

// --- reading -----------------------------------------------------------------

class _ReadingView extends ConsumerWidget {
  const _ReadingView({required this.picture});

  final ScreenshotPicture picture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Preview(picture: picture, maxHeight: 160),
        const SizedBox(height: 24),
        const Center(child: CircularProgressIndicator()),
        const SizedBox(height: 16),
        Text(
          l10n.screenshotReading,
          key: const Key('screenshot-reading'),
          style: theme.textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          l10n.screenshotReadingHint,
          style: theme.textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        AppSecondaryButton(
          key: const Key('screenshot-cancel'),
          label: l10n.screenshotCancelAction,
          icon: Icons.close,
          onPressed: () =>
              unawaited(ref.read(screenshotSessionProvider.notifier).cancel()),
        ),
      ],
    );
  }
}

// --- review ------------------------------------------------------------------

class _ReviewView extends ConsumerWidget {
  const _ReviewView({required this.picture, required this.reading});

  final ScreenshotPicture picture;
  final OcrReading reading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final uncertain = reading.uncertainWords;
    final links = reading.links;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _Preview(picture: picture, maxHeight: 220),
        const SizedBox(height: 16),
        AppNotice(
          key: const Key('screenshot-unverified'),
          message: l10n.screenshotUnverifiedNotice,
          icon: Icons.warning_amber_outlined,
          emphasis: true,
        ),
        if (reading.isPoor)
          AppNotice(
            key: const Key('screenshot-poor'),
            message: l10n.screenshotPoorQualityNotice,
            icon: Icons.blur_on_outlined,
            emphasis: true,
          ),
        if (reading.containsArabic)
          AppNotice(
            key: const Key('screenshot-arabic'),
            message: l10n.screenshotArabicNotice,
            icon: Icons.translate_outlined,
          ),
        AppSection(
          heading: l10n.screenshotReadHeading,
          children: <Widget>[
            _RecognisedText(reading: reading),
            if (uncertain.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                l10n.screenshotUncertainLegend,
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
        if (links.isNotEmpty)
          AppSection(
            key: const Key('screenshot-links'),
            heading: l10n.screenshotLinksHeading,
            trailingNotice: l10n.screenshotLinksNotice,
            children: <Widget>[
              for (final link in links)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  // Exactly as read, isolated left to right so a
                  // right-to-left line cannot reorder it; plain text,
                  // nothing to tap (Constitution III).
                  child: Text(
                    bidiIsolateHost(link),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              if (reading.possiblySplit.isNotEmpty)
                AppNotice(
                  key: const Key('screenshot-split-link'),
                  message: l10n.screenshotSplitLinkNotice,
                  icon: Icons.wrap_text_outlined,
                  emphasis: true,
                ),
            ],
          ),
        if (uncertain.isNotEmpty)
          AppSection(
            key: const Key('screenshot-uncertain'),
            heading: l10n.screenshotUncertainHeading,
            children: <Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  for (final word in uncertain)
                    Chip(label: Text(bidiIsolateContent(word))),
                ],
              ),
            ],
          ),
        const SizedBox(height: 8),
        AppPrimaryButton(
          key: const Key('screenshot-use-text'),
          label: l10n.screenshotUseTextAction,
          icon: Icons.edit_outlined,
          onPressed: () => _useText(ref, context),
        ),
        const SizedBox(height: 12),
        AppSecondaryButton(
          key: const Key('screenshot-choose-another'),
          label: l10n.screenshotChooseAnotherAction,
          icon: Icons.photo_library_outlined,
          onPressed: () =>
              unawaited(ref.read(screenshotSessionProvider.notifier).pick()),
        ),
        const SizedBox(height: 12),
        const _TypeInsteadButton(),
      ],
    );
  }

  /// Puts the text, as read, in the input field for editing (S02). Sends
  /// nothing: S02 leads to the ordinary consent step.
  void _useText(WidgetRef ref, BuildContext context) {
    ref.read(sharedTextOriginProvider.notifier).clear();
    ref.read(inputControllerProvider.notifier).onTextChanged(reading.text);
    ref.read(screenshotSessionProvider.notifier).handOver();
    unawaited(context.push('/input'));
  }
}

/// The recognised text, with uncertain words given a wavy underline.
class _RecognisedText extends StatelessWidget {
  const _RecognisedText({required this.reading});

  final OcrReading reading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = reading.text;
    final base = theme.textTheme.bodyLarge;
    final uncertainStyle = base?.copyWith(
      decoration: TextDecoration.underline,
      decorationStyle: TextDecorationStyle.wavy,
      decorationColor: theme.colorScheme.error,
      decorationThickness: 2,
    );
    final spans = <TextSpan>[];
    var cursor = 0;
    for (final range in reading.uncertainRanges) {
      if (range.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, range.start)));
      }
      spans.add(
        TextSpan(
          text: text.substring(range.start, range.end),
          style: uncertainStyle,
        ),
      );
      cursor = range.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }

    return Container(
      key: const Key('screenshot-text'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outline),
        borderRadius: BorderRadius.circular(8),
      ),
      // Plain text, no recogniser: nothing in it can be tapped or opened.
      child: Text.rich(
        TextSpan(style: base, children: spans),
        textDirection: contentDirection(text, Directionality.of(context)),
      ),
    );
  }
}

// --- problems ----------------------------------------------------------------

class _ProblemView extends ConsumerWidget {
  const _ProblemView({required this.problem, required this.picture});

  final ScreenshotProblem problem;
  final ScreenshotPicture? picture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final session = ref.read(screenshotSessionProvider.notifier);
    final shown = picture;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (shown != null) ...<Widget>[
          _Preview(picture: shown, maxHeight: 160),
          const SizedBox(height: 16),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ExcludeSemantics(
              child: Icon(Icons.info_outline, color: theme.colorScheme.error),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _message(l10n, problem),
                key: const Key('screenshot-problem'),
                style: theme.textTheme.bodyLarge,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        if (shown != null && problem.canRetry) ...<Widget>[
          AppPrimaryButton(
            key: const Key('screenshot-retry'),
            label: l10n.screenshotTryAgainAction,
            icon: Icons.refresh,
            onPressed: () => unawaited(session.read()),
          ),
          const SizedBox(height: 12),
        ],
        AppSecondaryButton(
          key: const Key('screenshot-choose-another'),
          label: l10n.screenshotChooseAnotherAction,
          icon: Icons.photo_library_outlined,
          onPressed: () => unawaited(session.pick()),
        ),
        const SizedBox(height: 12),
        const _TypeInsteadButton(),
      ],
    );
  }

  static String _message(AppLocalizations l10n, ScreenshotProblem problem) =>
      switch (problem) {
        ScreenshotProblem.tooLarge => l10n.screenshotProblemTooLarge,
        ScreenshotProblem.unsupported => l10n.screenshotProblemUnsupported,
        ScreenshotProblem.damaged => l10n.screenshotProblemDamaged,
        ScreenshotProblem.unreadable => l10n.screenshotProblemUnreadable,
        ScreenshotProblem.noPicker => l10n.screenshotProblemNoPicker,
        ScreenshotProblem.noText => l10n.screenshotProblemNoText,
        ScreenshotProblem.timedOut => l10n.screenshotProblemTimedOut,
        ScreenshotProblem.engineUnavailable ||
        ScreenshotProblem.failed => l10n.screenshotProblemEngine,
      };
}

// --- shared pieces -----------------------------------------------------------

class _TypeInsteadButton extends ConsumerWidget {
  const _TypeInsteadButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return AppSecondaryButton(
      key: const Key('screenshot-type-instead'),
      label: l10n.screenshotTypeInsteadAction,
      icon: Icons.keyboard_outlined,
      onPressed: () {
        // Drops the picture with the session text.
        ref.read(inputControllerProvider.notifier).reset();
        context.pushReplacement('/input');
      },
    );
  }
}

/// The OCR language choice: chips, at least one always on.
class _LanguageChoice extends ConsumerWidget {
  const _LanguageChoice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final selected = ref.watch(ocrLanguagesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(l10n.screenshotLanguagesLabel, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: <Widget>[
            for (final language in OcrLanguage.values)
              FilterChip(
                key: Key('ocr-language-${language.code}'),
                label: Text(ocrLanguageName(l10n, language)),
                selected: selected.contains(language),
                onSelected: (_) =>
                    ref.read(ocrLanguagesProvider.notifier).toggle(language),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(l10n.screenshotLanguagesHint, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

/// The interface name of [language].
String ocrLanguageName(AppLocalizations l10n, OcrLanguage language) =>
    switch (language) {
      OcrLanguage.hebrew => l10n.ocrLanguageHebrew,
      OcrLanguage.arabic => l10n.ocrLanguageArabic,
      OcrLanguage.english => l10n.ocrLanguageEnglish,
    };

/// The picture, at most [maxHeight] tall; tapping it opens [showPictureViewer].
class _Preview extends StatelessWidget {
  const _Preview({required this.picture, this.maxHeight = 320});

  final ScreenshotPicture picture;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          button: true,
          label: l10n.screenshotPictureSemantics,
          child: InkWell(
            key: const Key('screenshot-preview'),
            onTap: () => unawaited(showPictureViewer(context, picture)),
            child: Container(
              constraints: BoxConstraints(maxHeight: maxHeight),
              decoration: BoxDecoration(
                border: Border.all(color: theme.colorScheme.outlineVariant),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ExcludeSemantics(
                child: Image(
                  image: picture.image,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            key: const Key('screenshot-enlarge'),
            onPressed: () => unawaited(showPictureViewer(context, picture)),
            icon: const Icon(Icons.zoom_in),
            label: Text(l10n.screenshotEnlargeAction),
          ),
        ),
      ],
    );
  }
}

/// Shows [picture] full screen, zoomable, to compare it with the text.
Future<void> showPictureViewer(
  BuildContext context,
  ScreenshotPicture picture,
) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (context) {
        final l10n = AppLocalizations.of(context)!;
        return Scaffold(
          appBar: AppBar(title: Text(l10n.screenshotViewerTitle)),
          body: SafeArea(
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(l10n.screenshotViewerHint),
                ),
                Expanded(
                  child: InteractiveViewer(
                    key: const Key('screenshot-viewer'),
                    maxScale: 6,
                    child: Center(
                      child: Image(
                        image: picture.image,
                        fit: BoxFit.contain,
                        semanticLabel: l10n.screenshotViewerTitle,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
