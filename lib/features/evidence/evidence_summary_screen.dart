/// S03b "What the checks found" (FR-27, PRD Amendment 005).
///
/// One screen for one text: a section per released check, each in its own
/// words, with its status, classified evidence, provenance and limitations.
///
/// Guarantees:
///  - **No combined verdict.** Nothing on this screen merges the checks into
///    a level, score or verdict; the AI level appears only inside the AI
///    section (FR-27-05, contract invariant 1).
///  - **Its state lives and dies with the screen** (research R1). The subject
///    text and the request ids it is waiting for are fields of this `State`;
///    results are read from the two services and only when the attempt's
///    request id matches, so a result for another text never appears here.
///    Nothing is saved (FR-27-12).
///  - **Nothing is sent from here.** A run offer opens that check's own
///    consent screen, which alone transmits and then returns what it sent
///    (research R2; FR-27-06, FR-27-07).
///  - **Leaving releases what this screen started.** A run started here is
///    cancelled or cleared when the screen is popped, and "Back to home"
///    clears both checks and the input (Constitution VI).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/utils/url_extract.dart';
import 'package:phishguard/data/connectivity/online_status.dart';
import 'package:phishguard/domain/analysis/analysis_attempt.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart';
import 'package:phishguard/domain/urlcheck/url_check_service.dart';
import 'package:phishguard/features/evidence/evidence_adapters.dart';
import 'package:phishguard/features/evidence/evidence_model.dart';
import 'package:phishguard/features/evidence/evidence_section_card.dart';
import 'package:phishguard/features/evidence/recommendations.dart';
import 'package:phishguard/features/input/input_controller.dart';
import 'package:phishguard/features/references/references_dev_flag.dart';
import 'package:phishguard/features/references/references_evidence_card.dart';
import 'package:phishguard/features/report/post_exposure_sheet.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// What the summary is opened with (the route's `extra`).
final class EvidenceOpening {
  /// Creates the opening.
  const EvidenceOpening({
    required this.subject,
    this.aiRequestId,
    this.linkRequestId,
    this.linkSentWholeText = false,
  });

  /// The text the summary is about.
  final String subject;

  /// The AI analysis attempt already run on [subject], if any.
  final String? aiRequestId;

  /// The link check attempt already run on [subject], if any.
  final String? linkRequestId;

  /// True when the link check was run from "Check a link" on the user's own
  /// text, rather than on the addresses this summary extracted.
  final bool linkSentWholeText;
}

/// What a consent screen opened from the summary returns once it has sent.
sealed class RunStarted {
  const RunStarted({required this.requestId});

  /// The request the started check is keyed by.
  final String requestId;
}

/// The AI analysis was started from the consent step.
final class AiRunStarted extends RunStarted {
  /// Creates the record.
  const AiRunStarted({required super.requestId, required this.sentText});

  /// The text that was sent (the user may have edited it).
  final String sentText;
}

/// The link check was started from the link-run confirmation.
final class LinkRunStarted extends RunStarted {
  /// Creates the record.
  const LinkRunStarted({
    required super.requestId,
    required this.sentCount,
    required this.omittedCount,
  });

  /// How many addresses were sent.
  final int sentCount;

  /// How many found addresses did not fit and were not sent.
  final int omittedCount;
}

/// The evidence summary screen.
class EvidenceSummaryScreen extends ConsumerStatefulWidget {
  /// Creates the screen; [opening] is null when the route was reached
  /// without one (it then shows an empty state).
  const EvidenceSummaryScreen({required this.opening, super.key});

  /// What the screen is about.
  final EvidenceOpening? opening;

  @override
  ConsumerState<EvidenceSummaryScreen> createState() =>
      _EvidenceSummaryScreenState();
}

class _EvidenceSummaryScreenState extends ConsumerState<EvidenceSummaryScreen> {
  // --- the session (research R1) ---------------------------------------------
  late final String _subject;
  String? _aiRequestId;
  String? _aiSentText;
  bool _aiStartedHere = false;
  String? _linkRequestId;
  int? _linkSentAddresses;
  bool _linkStartedHere = false;
  String? _inputBefore;

  @override
  void initState() {
    super.initState();
    final opening = widget.opening;
    _subject = opening?.subject ?? '';
    _aiRequestId = opening?.aiRequestId;
    _aiSentText = opening?.aiRequestId == null ? null : _subject;
    _linkRequestId = opening?.linkRequestId;
    _linkSentAddresses = null;
  }

  // --- reading the two checks ------------------------------------------------

  AiCheckInput _aiInput(AnalysisAttempt attempt) {
    final id = _aiRequestId;
    if (id == null || attempt.requestId != id) {
      return const AiNotRun();
    }
    return switch (attempt.state) {
      IdleState() => const AiNotRun(),
      PendingState() => const AiRunning(),
      DoneState(:final report) => AiDone(
        report,
        edited: _aiSentText != null && _aiSentText != _subject,
      ),
      FailedState(:final error) => AiFailed(error),
      CancelledState() => const AiNotRun(cancelled: true),
    };
  }

  LinkCheckInput _linkInput(UrlCheckAttempt attempt) {
    final id = _linkRequestId;
    if (id == null || attempt.requestId != id) {
      return extractUrls(_subject).isEmpty
          ? const LinkNoAddress()
          : const LinkNotRun();
    }
    return switch (attempt.state) {
      UrlCheckIdle() => const LinkNotRun(),
      UrlCheckPending() => const LinkRunning(),
      UrlCheckDone(:final result) => LinkDone(
        result,
        sentAddresses: _linkSentAddresses,
      ),
      UrlCheckFailed(:final error) => LinkFailed(error),
    };
  }

  // --- running a missing check (FR-27-06) ------------------------------------

  Future<void> _runAi() async {
    // The consent step shows the input controller's text, editable. Opened
    // from the link findings, that holds another flow's text: remember it,
    // to put it back when this screen is left.
    if (widget.opening?.aiRequestId == null) {
      _inputBefore ??= ref.read(inputControllerProvider).text;
    }
    ref.read(inputControllerProvider.notifier).onTextChanged(_subject);
    final started = await context.push<AiRunStarted>(
      '/consent?returnTo=evidence',
    );
    if (!mounted || started == null) return;
    setState(() {
      _aiRequestId = started.requestId;
      _aiSentText = started.sentText;
      _aiStartedHere = true;
    });
  }

  Future<void> _runLink() async {
    final started = await context.push<LinkRunStarted>(
      '/evidence/link-consent',
      extra: _subject,
    );
    if (!mounted || started == null) return;
    setState(() {
      _linkRequestId = started.requestId;
      _linkSentAddresses = started.sentCount;
      _linkStartedHere = true;
    });
  }

  /// Cancels or clears what this screen started, so a result for this text
  /// does not linger behind a screen that no longer shows it.
  ///
  /// A check whose own screen is underneath (the summary was opened from it)
  /// is left alone: that screen shows the service's latest attempt, which
  /// may be a retry started here.
  void _releaseOwnRuns() {
    final opening = widget.opening;
    if (_inputBefore case final before?) {
      ref.read(inputControllerProvider.notifier).onTextChanged(before);
    }
    if (_aiStartedHere &&
        opening?.aiRequestId == null &&
        ref.read(analysisServiceProvider).requestId == _aiRequestId) {
      ref.read(analysisServiceProvider.notifier)
        ..cancel()
        ..reset();
    }
    if (_linkStartedHere &&
        opening?.linkRequestId == null &&
        ref.read(urlCheckServiceProvider).requestId == _linkRequestId) {
      ref.read(urlCheckServiceProvider.notifier)
        ..cancel()
        ..reset();
    }
  }

  void _goHome() {
    ref.read(analysisServiceProvider.notifier)
      ..cancel()
      ..reset();
    ref.read(urlCheckServiceProvider.notifier)
      ..cancel()
      ..reset();
    ref.read(inputControllerProvider.notifier).reset();
    context.go('/home');
  }

  // --- build -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    if (widget.opening == null || _subject.trim().isEmpty) {
      return Scaffold(
        appBar: AppBar(title: _Title(l10n.evidenceTitle)),
        body: SafeArea(
          child: Padding(
            padding: kPagePadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(l10n.evidenceAbsentBody, style: theme.textTheme.bodyLarge),
                const SizedBox(height: 16),
                AppSecondaryButton(
                  key: const Key('evidence-home'),
                  label: l10n.reportBackHomeAction,
                  icon: Icons.home_outlined,
                  onPressed: _goHome,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final aiAttempt = ref.watch(analysisServiceProvider);
    final linkAttempt = ref.watch(urlCheckServiceProvider);
    final offline = ref.watch(isOfflineProvider);

    final aiInput = _aiInput(aiAttempt);
    final linkInput = _linkInput(linkAttempt);
    final ai = aiSection(
      l10n,
      aiInput,
      context: RunContext(offline: offline, busy: aiAttempt.isPending),
    );
    final link = linkSection(
      l10n,
      linkInput,
      context: RunContext(offline: offline, busy: linkAttempt.isPending),
    );
    final summary = EvidenceSummary(
      sections: <CheckSection>[ai, link],
      recommendations: recommendationsFor(
        l10n,
        ai: aiInput is AiDone ? aiInput.report : null,
        link: linkInput is LinkDone ? linkInput.result : null,
      ),
    );

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _releaseOwnRuns();
      },
      child: Scaffold(
        appBar: AppBar(title: _Title(l10n.evidenceTitle)),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: kPagePadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(l10n.evidenceIntro, style: theme.textTheme.bodyLarge),
                const SizedBox(height: 16),
                _Overview(sections: summary.sections),
                const SizedBox(height: 16),
                for (final section in summary.sections)
                  EvidenceSectionCard(
                    section: section,
                    runLabel: section.kind == CheckKind.aiAnalysis
                        ? l10n.evidenceRunAi
                        : l10n.evidenceRunLink,
                    onRun: switch (section.kind) {
                      CheckKind.aiAnalysis => () => unawaited(_runAi()),
                      CheckKind.linkStructure => () => unawaited(_runLink()),
                      null => null,
                    },
                  ),
                // FR-30, development builds only (Feature 009): a separate
                // card, not a section; it changes neither the overview nor
                // the recommendations (FR-30-21).
                if (!kReleaseMode &&
                    ref.watch(officialReferencesEnabledProvider))
                  ReferencesEvidenceCard(subject: _subject),
                _Recommendations(items: summary.recommendations),
                AppNotice(
                  message: l10n.evidenceNoneOfTheChecks,
                  emphasis: true,
                ),
                AppNotice(
                  message: l10n.evidenceNotSavedNotice,
                  icon: Icons.delete_outline,
                ),
                AppSecondaryButton(
                  key: const Key('evidence-already-responded'),
                  label: l10n.reportAlreadyClickedAction,
                  icon: Icons.report_problem_outlined,
                  onPressed: () => unawaited(showPostExposureSheet(context)),
                ),
                const SizedBox(height: 12),
                AppSecondaryButton(
                  key: const Key('evidence-home'),
                  label: l10n.reportBackHomeAction,
                  icon: Icons.home_outlined,
                  onPressed: _goHome,
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The status of every check at a glance: one row each, word plus icon.
class _Overview extends StatelessWidget {
  const _Overview({required this.sections});

  final List<CheckSection> sections;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: kPagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                l10n.evidenceOverviewHeading,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (final s in sections)
              Semantics(
                key: ValueKey('evidence-status-${s.kind?.name ?? 'dev'}'),
                label: l10n.evidenceStatusSemantics(
                  s.title,
                  statusWord(l10n, s.status),
                ),
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  // The status takes only the width it needs (at most
                  // 45%), and the check's name the rest, so neither is
                  // squeezed by an empty gap.
                  child: LayoutBuilder(
                    builder: (context, constraints) => Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          statusIcon(s.status),
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            s.title,
                            style: theme.textTheme.bodyLarge,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth * 0.45,
                          ),
                          child: Text(
                            statusWord(l10n, s.status),
                            textAlign: TextAlign.end,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The practical next steps, each with the evidence it rests on.
class _Recommendations extends StatelessWidget {
  const _Recommendations({required this.items});

  final List<Recommendation> items;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return AppSection(
      heading: l10n.evidenceRecsHeading,
      children: <Widget>[
        Text(l10n.evidenceRecsIntro, style: small),
        const SizedBox(height: 12),
        for (final (index, rec) in items.indexed)
          Padding(
            key: ValueKey('evidence-recommendation-$index'),
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ExcludeSemantics(
                  child: Icon(
                    rec.fromAi
                        ? Icons.psychology_outlined
                        : Icons.arrow_forward,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(rec.text, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: 2),
                      Text(
                        l10n.evidenceBasisLabel(rec.basis.join('; ')),
                        style: small,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The app bar title, shrunk rather than cut off at large text sizes, so the
/// whole name stays readable (NFR-08).
class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(text),
  );
}
