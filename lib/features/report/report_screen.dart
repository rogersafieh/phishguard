/// S03 Report (T055, T058, T111) and the in-flight / failure / cancelled
/// states that share the same route.
///
/// Guarantees asserted by T070, T106 and T107:
///  - the risk level is a Hebrew word plus an icon, never colour alone, and
///    there is no numeric probability, percentage or confidence anywhere
///    (FR-007, Constitution IV);
///  - the default view does NOT echo the pasted text — it is reachable only
///    through the single explicit "view the text I analysed" affordance, so
///    the visible region is screenshot-safe (FR-007);
///  - every URL is inert: plain [Text] inside a bidi isolate, with no
///    recogniser, no `Linkify`, no `url_launcher`, and no tap handler of any
///    kind (T058, FR-005, NFR-13);
///  - `unknown` offers "edit input and analyse again" and never "retry
///    analysis", which is reserved for the failure state (FR-007, FR-010);
///  - a failure shows no risk level at all and preserves the user's text
///    (FR-010);
///  - the language-scope limitation is lifted next to the badge instead of
///    being buried in the limitations list (T111, FR-016).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/ui/content_direction.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/core/utils/redact.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';
import 'package:phishguard/features/evidence/evidence_summary_screen.dart';
import 'package:phishguard/features/input/input_controller.dart';
import 'package:phishguard/features/report/post_exposure_sheet.dart';
import 'package:phishguard/features/report/report_controller.dart';
import 'package:phishguard/features/report/risk_level_badge.dart';
import 'package:phishguard/features/report/share_warning.dart';
import 'package:phishguard/features/report/view_text_modal.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The report route: progress, report, failure, or cancelled.
class ReportScreen extends ConsumerWidget {
  /// Creates the [ReportScreen].
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final view = ref.watch(reportViewStateProvider);

    return Scaffold(
      appBar: AppBar(
        // The screen's name in every state (Feature 010): the state itself,
        // such as "not completed", is the body's heading, said once.
        title: Text(l10n.reportTitle),
      ),
      body: SafeArea(
        child: switch (view) {
          ReportProgress() => const _ProgressView(),
          ReportReady(:final report, :final offersEditAndReanalyse) =>
            _ReportView(
              report: report,
              offersEditAndReanalyse: offersEditAndReanalyse,
            ),
          ReportFailure(:final error) => _FailureView(error: error),
          ReportCancelled() => const _CancelledView(),
          ReportAbsent() => const _AbsentView(),
        },
      ),
    );
  }
}

// --- in flight ---------------------------------------------------------------

class _ProgressView extends ConsumerWidget {
  const _ProgressView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: kPagePadding,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const CircularProgressIndicator(),
            const SizedBox(height: 24),
            Text(
              l10n.analysisProgressTitle,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.analysisProgressBody,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            AppSecondaryButton(
              label: l10n.analysisCancelAction,
              icon: Icons.close,
              onPressed: () => cancelAnalysis(ref),
            ),
          ],
        ),
      ),
    );
  }
}

// --- the report --------------------------------------------------------------

class _ReportView extends ConsumerWidget {
  const _ReportView({
    required this.report,
    required this.offersEditAndReanalyse,
  });

  final RiskReport report;
  final bool offersEditAndReanalyse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    // T111: the language-scope caveat is pulled out of `limitations` and given
    // the same weight as a core reason, right under the badge, so it cannot be
    // missed. The remaining limitations keep their own section. Matching is by
    // exact sentence because the contract types `limitations` as `string[]`,
    // and this literal is kept byte-identical to the server constant.
    final scopeNotice = l10n.reportLanguageScopeLimitation;
    final hasScopeNotice = report.limitations.contains(scopeNotice);
    final otherLimitations =
        report.limitations.where((entry) => entry != scopeNotice).toList();

    return SingleChildScrollView(
      padding: kPagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          RiskLevelBadge(level: report.riskLevel),
          const SizedBox(height: 16),

          if (hasScopeNotice)
            AppNotice(
              message: scopeNotice,
              icon: Icons.translate_outlined,
              emphasis: true,
            ),

          AppNotice(message: l10n.reportNoGuaranteeNotice),

          AppSection(
            heading: l10n.reportReasonsHeading,
            children: <Widget>[
              for (final reason in report.reasons)
                _ReasonRow(reason: reason),
            ],
          ),

          AppSection(
            heading: l10n.reportActionsHeading,
            children: <Widget>[
              AppBulletList(
                icon: Icons.arrow_forward,
                items: report.recommendedActions,
                itemsAreContent: true,
              ),
              const SizedBox(height: 4),
              Text(
                l10n.reportIndependentVerification,
                style: theme.textTheme.bodyMedium,
              ),
              // FR-16: warn someone else without passing the message on.
              // Fixed sentences only; previewed before the share sheet opens.
              if (offersShareableWarning(report.riskLevel)) ...<Widget>[
                const SizedBox(height: 12),
                AppSecondaryButton(
                  key: const Key('share-warning-open'),
                  label: l10n.shareWarningAction,
                  icon: Icons.share_outlined,
                  onPressed: () =>
                      unawaited(showShareWarningSheet(context, ref, report)),
                ),
              ],
            ],
          ),

          if (report.urlFindings.isNotEmpty)
            AppSection(
              heading: l10n.reportUrlFindingsHeading,
              trailingNotice: l10n.reportUrlNotClickableNotice,
              children: <Widget>[
                for (final finding in report.urlFindings)
                  _UrlFindingRow(finding: finding),
              ],
            ),

          if (otherLimitations.isNotEmpty)
            AppSection(
              heading: l10n.reportLimitationsHeading,
              children: <Widget>[
                AppBulletList(items: otherLimitations, itemsAreContent: true),
              ],
            ),

          _AnalyzedAt(analyzedAt: report.analyzedAt),
          const SizedBox(height: 16),

          // FR-27: every check on this text in one place. Opening it sends
          // nothing; the link check is offered there with its own consent.
          AppSecondaryButton(
            key: const Key('evidence-open'),
            label: l10n.evidenceOpenAction,
            icon: Icons.fact_check_outlined,
            onPressed: () => _openEvidence(ref, context),
          ),
          const SizedBox(height: 12),

          AppSecondaryButton(
            label: l10n.reportViewTextAction,
            icon: Icons.visibility_outlined,
            onPressed: () => unawaited(showViewTextModal(context)),
          ),
          const SizedBox(height: 12),
          AppSecondaryButton(
            label: l10n.reportAlreadyClickedAction,
            icon: Icons.report_problem_outlined,
            onPressed: () => unawaited(showPostExposureSheet(context)),
          ),

          // FR-007: `unknown` gets "edit input and analyse again". "Retry
          // analysis" appears only in the failure state, never here.
          if (offersEditAndReanalyse) ...<Widget>[
            const SizedBox(height: 12),
            AppPrimaryButton(
              label: l10n.reportEditAndReanalyzeAction,
              icon: Icons.edit_outlined,
              onPressed: () => editInputAgain(ref, context),
            ),
          ],

          const SizedBox(height: 12),
          AppSecondaryButton(
            label: l10n.reportBackHomeAction,
            icon: Icons.home_outlined,
            onPressed: () => _leaveFlow(ref, context),
          ),
        ],
      ),
    );
  }
}

class _ReasonRow extends StatelessWidget {
  const _ReasonRow({required this.reason});

  final RiskReason reason;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final snippet = reason.evidenceSnippet;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ExcludeSemantics(
                child: Icon(
                  Icons.flag_outlined,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 10),
              // The model's own words: their own direction (FR-29-05).
              Expanded(
                child: Text(
                  reason.text,
                  style: theme.textTheme.bodyMedium,
                  textDirection: contentDirection(
                    reason.text,
                    Directionality.of(context),
                  ),
                ),
              ),
            ],
          ),
          // Short, server-redacted quote. Rendered as plain text — never as a
          // link, even when it happens to contain a URL-like fragment.
          //
          // Re-truncated client-side to the contract bound (`data-model.md:
          // RiskReason.evidenceSnippet`, max 120). Without this the screen
          // renders whatever the server sent, so a buggy or hostile response
          // could echo the whole pasted message back onto the default report
          // view and defeat FR-007's screenshot-safety guarantee.
          if (snippet != null && snippet.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 28, top: 4),
              child: Text(
                truncateSnippet(snippet, kMaxEvidenceSnippetLength),
                textDirection: contentDirection(
                  snippet,
                  Directionality.of(context),
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontStyle: FontStyle.italic,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One URL finding, rendered deliberately inert (T058).
///
/// The hostname goes through [bidiIsolateHost] so a right-to-left run around
/// it cannot reorder its labels and make one domain look like another. It is a
/// plain [Text]: no [TextSpan.recognizer], no tap target, nothing to open.
class _UrlFindingRow extends StatelessWidget {
  const _UrlFindingRow({required this.finding});

  final UrlFinding finding;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            bidiIsolateHost(finding.host),
            style: theme.textTheme.bodyLarge?.copyWith(
              fontFamily: 'monospace',
              fontWeight: FontWeight.bold,
            ),
          ),
          if (finding.flags.isNotEmpty)
            Text(
              '${l10n.reportUrlFlagsLabel}: ${finding.flags.join(', ')}',
              style: theme.textTheme.bodySmall,
            ),
          if (finding.limits.isNotEmpty)
            Text(
              '${l10n.reportUrlLimitsLabel}: ${finding.limits.join(', ')}',
              style: theme.textTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}

/// The analysis timestamp, labelled as device-clock based (T108).
///
/// The value shown is exactly the report's `analyzedAt`. The screen never
/// reads the ambient clock here, so a wrong device clock is surfaced as-is and
/// is never silently "corrected" into something that looks plausible.
class _AnalyzedAt extends StatelessWidget {
  const _AnalyzedAt({required this.analyzedAt});

  final DateTime analyzedAt;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final local = analyzedAt.toLocal();
    final stamp = '${_two(local.day)}.${_two(local.month)}.${local.year} '
        '${_two(local.hour)}:${_two(local.minute)}';

    return Text(
      '${l10n.reportAnalyzedAtDeviceClock}: $stamp',
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
}

// --- failure / cancelled / absent -------------------------------------------

class _FailureView extends ConsumerWidget {
  const _FailureView({required this.error});

  final AppError error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: kPagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ExcludeSemantics(
                child: Icon(
                  Icons.cloud_off_outlined,
                  size: 32,
                  color: theme.colorScheme.error,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.failureTitle,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(_reasonFor(l10n, error), style: theme.textTheme.bodyLarge),
          const SizedBox(height: 16),
          // FR-010: no risk level is shown for a failed attempt.
          AppNotice(message: l10n.failureNoRiskLevelNotice),
          AppNotice(
            message: l10n.failureRetryNeedsConsentNotice,
            icon: Icons.lock_outline,
          ),
          AppPrimaryButton(
            label: l10n.failureRetryAction,
            icon: Icons.refresh,
            onPressed: () => retryAnalysis(ref, context),
          ),
          const SizedBox(height: 12),
          // FR-27: the summary states why the AI analysis is unavailable, and
          // offers the checks that can still run (such as the link check on
          // a server with no AI key), each with its own consent.
          AppSecondaryButton(
            key: const Key('evidence-open'),
            label: l10n.evidenceOpenAction,
            icon: Icons.fact_check_outlined,
            onPressed: () => _openEvidence(ref, context),
          ),
          const SizedBox(height: 12),
          AppSecondaryButton(
            label: l10n.failureEditAction,
            icon: Icons.edit_outlined,
            onPressed: () => editInputAgain(ref, context),
          ),
          const SizedBox(height: 12),
          AppSecondaryButton(
            label: l10n.reportBackHomeAction,
            icon: Icons.home_outlined,
            onPressed: () => _leaveFlow(ref, context),
          ),
        ],
      ),
    );
  }

  /// Maps the error variant to a Hebrew explanation.
  ///
  /// Switches on the variant, never on a server-provided message, so no
  /// upstream English text or payload fragment can reach the screen
  /// (Constitution III, VI).
  String _reasonFor(AppLocalizations l10n, AppError error) {
    return switch (error) {
      NetworkError() => l10n.failureNetwork,
      TimeoutError() => l10n.failureTimeout,
      SchemaInvalidError() => l10n.failureSchemaInvalid,
      RefusedError() => l10n.failureRefused,
      UpstreamError() => l10n.failureUpstream,
      NotConfiguredError() => l10n.failureNotConfigured,
      RateLimitedError(:final retryAfter) => retryAfter == null
          ? l10n.failureRateLimited
          : l10n.failureRateLimitedWithWait(_minutes(retryAfter)),
      UnauthorizedError() => l10n.failureUnauthorized,
      BadRequestError() => l10n.failureBadRequest,
      CancelledError() => l10n.cancelledBody,
      InternalError() => l10n.failureInternal,
    };
  }

  /// Rounds a wait UP to whole minutes (FR-014): telling a user to wait
  /// "0 minutes" when 20 seconds remain would send them straight back into
  /// another rejection.
  static int _minutes(Duration retryAfter) =>
      (retryAfter.inSeconds / 60).ceil().clamp(1, 1 << 30);
}

class _CancelledView extends ConsumerWidget {
  const _CancelledView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: kPagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.cancelledTitle,
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          // FR-009: honest that the abort is best-effort. It must not claim
          // the upstream call stopped or that the text was never processed.
          Text(l10n.cancelledBody, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 24),
          AppPrimaryButton(
            label: l10n.failureEditAction,
            icon: Icons.edit_outlined,
            onPressed: () => editInputAgain(ref, context),
          ),
          const SizedBox(height: 12),
          AppSecondaryButton(
            label: l10n.reportBackHomeAction,
            icon: Icons.home_outlined,
            onPressed: () => _leaveFlow(ref, context),
          ),
        ],
      ),
    );
  }
}

class _AbsentView extends ConsumerWidget {
  const _AbsentView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: kPagePadding,
        child: AppSecondaryButton(
          label: l10n.reportBackHomeAction,
          icon: Icons.home_outlined,
          onPressed: () => _leaveFlow(ref, context),
        ),
      ),
    );
  }
}

/// FR-27: opens "What the checks found" for the analysed text. Opening it
/// sends nothing.
void _openEvidence(WidgetRef ref, BuildContext context) => unawaited(
      context.push(
        '/evidence',
        extra: EvidenceOpening(
          subject: ref.read(inputControllerProvider).text,
          aiRequestId: ref.read(analysisServiceProvider).requestId,
        ),
      ),
    );

/// Leaves the flow and drops the suspicious text from memory, so it does not
/// linger behind a screen that no longer shows it (Constitution VI).
void _leaveFlow(WidgetRef ref, BuildContext context) {
  leaveFlow(
    ref,
    context,
    ref.read(inputControllerProvider.notifier).reset,
  );
}
