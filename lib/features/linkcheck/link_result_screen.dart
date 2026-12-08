/// FR-24 link check: the findings screen.
///
/// NOT A REPORT, AND IT MUST NOT READ LIKE ONE
/// -------------------------------------------
/// There is no risk badge here, no level, no score, no colour-coded verdict —
/// because the check that produced this did not examine what a level would
/// claim (Constitution IV, "No level is also an answer"). What the screen
/// offers instead is the one fact a user cannot easily get themselves plus an
/// honest account of what was and was not established:
///
///   1. **the registrable domain** — whose site this actually is;
///   2. findings that need attention (indicators);
///   3. verified ownership attribution, when a registry record has cleared
///      both evidence gates (currently none have, so this never appears);
///   4. neutral facts about the address;
///   5. **what was not checked** — including the explicit "nothing suspicious
///      was found", which is a limitation and is presented as one.
///
/// Guarantees asserted by widget tests:
///  - no risk level, score, percentage or safety wording anywhere;
///  - every host and domain is inert: plain [Text] inside a bidi isolate, with
///    no recogniser, no `Linkify`, no `url_launcher`, no tap handler
///    (NFR-13, FR-07);
///  - a finding whose code this build does not recognise still renders a row;
///  - the no-usable-URL case is stated in words, never shown as an empty
///    screen.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/domain/urlcheck/url_check_result.dart';
import 'package:phishguard/domain/urlcheck/url_check_service.dart';
import 'package:phishguard/features/evidence/evidence_summary_screen.dart';
import 'package:phishguard/features/linkcheck/evidence_strings.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The link-check findings route: progress, findings, or failure.
class LinkResultScreen extends ConsumerWidget {
  /// Creates the [LinkResultScreen].
  const LinkResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final attempt = ref.watch(urlCheckServiceProvider);

    return Scaffold(
      appBar: AppBar(
        // The screen's name in every state (Feature 010): "not completed" is
        // the body's heading, said once.
        title: Text(l10n.linkResultTitle),
      ),
      body: SafeArea(
        child: switch (attempt.state) {
          UrlCheckIdle() => const _AbsentView(),
          UrlCheckPending() => const _ProgressView(),
          UrlCheckDone(:final result) => _FindingsView(result: result),
          UrlCheckFailed(:final error) => _FailureView(error: error),
        },
      ),
    );
  }
}

// --- in flight ---------------------------------------------------------------

class _ProgressView extends StatelessWidget {
  const _ProgressView();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: kPagePadding,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const CircularProgressIndicator(),
            const SizedBox(height: 24),
            Text(
              l10n.linkCheckProgressTitle,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// --- findings ----------------------------------------------------------------

class _FindingsView extends ConsumerWidget {
  const _FindingsView({required this.result});

  final UrlCheckResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;

    return SingleChildScrollView(
      padding: kPagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // The standing notice. First, emphasised, and never conditional on
          // what was found: it is as necessary when findings exist as when
          // they do not.
          AppNotice(
            message: l10n.linkResultNotVerdictNotice,
            emphasis: true,
          ),

          if (result.foundNoUrl)
            _NoUrlFound()
          else
            for (final url in result.urls)
              _UrlCard(
                url: url,
                showHeading: result.urls.length > 1,
              ),

          if (result.messageFindings.isNotEmpty)
            AppSection(
              heading: l10n.linkResultMessageFindingsHeading,
              children: <Widget>[
                for (final finding in result.messageFindings)
                  _FindingRow(finding: finding),
              ],
            ),

          // Honest about the biggest gap between what the engine can do and
          // what it does today: the registry has cleared no human review, so
          // brand impersonation detection is inactive.
          AppNotice(
            message: l10n.linkResultRegistryInactiveNotice,
            icon: Icons.inventory_2_outlined,
          ),

          AppSection(
            heading: l10n.linkResultWhatNextHeading,
            children: <Widget>[
              Text(
                l10n.linkResultWhatNextBody,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),

          _CheckedAt(checkedAt: result.checkedAt),
          const SizedBox(height: 16),

          // FR-27: every check on this text in one place, each in its own
          // section. Opening it sends nothing.
          AppSecondaryButton(
            key: const Key('evidence-open'),
            label: l10n.evidenceOpenAction,
            icon: Icons.fact_check_outlined,
            onPressed: () {
              final attempt = ref.read(urlCheckServiceProvider);
              unawaited(
                context.push(
                  '/evidence',
                  extra: EvidenceOpening(
                    subject: attempt.text ?? '',
                    linkRequestId: attempt.requestId,
                    linkSentWholeText: true,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),

          AppPrimaryButton(
            label: l10n.linkResultNewCheckAction,
            icon: Icons.refresh,
            onPressed: () => _startOver(ref, context),
          ),
          const SizedBox(height: 12),
          AppSecondaryButton(
            label: l10n.reportBackHomeAction,
            icon: Icons.home_outlined,
            onPressed: () => _leave(ref, context),
          ),
        ],
      ),
    );
  }
}

/// The no-usable-URL case, stated rather than left as an empty screen.
class _NoUrlFound extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AppSection(
      heading: l10n.linkResultNoUrlTitle,
      children: <Widget>[
        Text(
          l10n.linkResultNoUrlBody,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}

/// One checked URL: the domain first, then the findings by kind.
class _UrlCard extends StatelessWidget {
  const _UrlCard({required this.url, required this.showHeading});

  final CheckedUrl url;
  final bool showHeading;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final attention = url.attentionFindings;
    final attribution = url.ofKind(UrlEvidenceKind.attribution);
    final observations = url.ofKind(UrlEvidenceKind.observation);
    final gaps = url.gapFindings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (showHeading) ...<Widget>[
          Text(
            l10n.linkResultUrlHeading(url.index + 1),
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
        ],

        // 1. The registrable domain — the headline fact.
        AppSection(
          heading: l10n.linkResultDomainHeading,
          trailingNotice: l10n.linkResultNotClickableNotice,
          children: <Widget>[
            if (url.registrableDomain == null)
              Text(
                l10n.linkResultDomainUnknown,
                style: theme.textTheme.bodyMedium,
              )
            else
              // Inert by construction: plain Text, bidi-isolated, no
              // recogniser and no gesture detector anywhere in this subtree.
              Text(
                bidiIsolateHost(url.registrableDomain!),
                textDirection: TextDirection.ltr,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.bold,
                ),
              ),
            const SizedBox(height: 8),
            Text(
              l10n.linkResultDomainExplanation,
              style: theme.textTheme.bodyMedium,
            ),
            if (url.host != null && url.host != url.registrableDomain)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.linkResultFullHostLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      bidiIsolateHost(url.host!),
                      textDirection: TextDirection.ltr,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontFamily: 'monospace'),
                    ),
                  ],
                ),
              ),
          ],
        ),

        // 2. Needs attention. An indicator means "worth looking at", and the
        //    strings say so — never "malicious".
        if (attention.isNotEmpty)
          AppSection(
            heading: l10n.linkResultAttentionHeading,
            children: <Widget>[
              for (final finding in attention)
                _FindingRow(finding: finding, icon: Icons.flag_outlined),
            ],
          ),

        // 3. Verified ownership. Currently unreachable: no registry record
        //    has cleared human review. The section exists so that when one
        //    does, attribution appears here and nowhere else.
        if (attribution.isNotEmpty)
          AppSection(
            heading: l10n.linkResultAttributionHeading,
            children: <Widget>[
              for (final finding in attribution)
                _FindingRow(finding: finding, icon: Icons.verified_outlined),
            ],
          ),

        // 4. Neutral facts.
        if (observations.isNotEmpty)
          AppSection(
            heading: l10n.linkResultObservationsHeading,
            children: <Widget>[
              for (final finding in observations)
                _FindingRow(finding: finding, icon: Icons.info_outline),
            ],
          ),

        // 5. What was not established — including "nothing suspicious found",
        //    which belongs here rather than being dressed as a result.
        if (gaps.isNotEmpty)
          AppSection(
            heading: l10n.linkResultGapsHeading,
            children: <Widget>[
              for (final finding in gaps)
                _FindingRow(finding: finding, icon: Icons.help_outline),
            ],
          ),
      ],
    );
  }
}

/// One finding: its Hebrew explanation plus its provenance.
class _FindingRow extends StatelessWidget {
  const _FindingRow({required this.finding, this.icon});

  final UrlFindingItem finding;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ExcludeSemantics(
            child: Icon(
              icon ?? Icons.circle,
              size: icon == null ? 8 : 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  evidenceText(l10n, finding),
                  style: theme.textTheme.bodyMedium,
                ),
                // Provenance: which source said it, and which version of that
                // source. This is what makes a finding checkable rather than
                // merely asserted.
                Text(
                  '${l10n.linkResultSourceLabel}: '
                  '${finding.source} (${finding.sourceVersion})',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The server's check timestamp, labelled as such.
class _CheckedAt extends StatelessWidget {
  const _CheckedAt({required this.checkedAt});

  final DateTime checkedAt;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final local = checkedAt.toLocal();
    final stamp = '${_two(local.day)}.${_two(local.month)}.${local.year} '
        '${_two(local.hour)}:${_two(local.minute)}';
    return Text(
      '${l10n.linkResultCheckedAtLabel}: $stamp',
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
}

// --- failure / absent --------------------------------------------------------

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
          // A failed check produces no findings at all, and says so rather
          // than showing a partial or reassuring result (FR-12).
          AppNotice(message: l10n.failureNoRiskLevelNotice),
          AppNotice(
            message: l10n.failureRetryNeedsConsentNotice,
            icon: Icons.lock_outline,
          ),
          AppPrimaryButton(
            label: l10n.failureRetryAction,
            icon: Icons.refresh,
            onPressed: () => _startOver(ref, context),
          ),
          const SizedBox(height: 12),
          AppSecondaryButton(
            label: l10n.reportBackHomeAction,
            icon: Icons.home_outlined,
            onPressed: () => _leave(ref, context),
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

  /// Rounds a wait UP to whole minutes: telling a user to wait "0 minutes"
  /// would send them straight back into another rejection.
  static int _minutes(Duration retryAfter) =>
      (retryAfter.inSeconds / 60).ceil().clamp(1, 1 << 30);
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
          onPressed: () => _leave(ref, context),
        ),
      ),
    );
  }
}

/// Returns to the paste screen for a fresh check.
///
/// Resets the attempt first, so the next send starts from idle and must mint
/// its own consent — a retry can never reuse the previous decision.
void _startOver(WidgetRef ref, BuildContext context) {
  ref.read(urlCheckServiceProvider.notifier).reset();
  context.go('/link');
}

/// Leaves the flow and drops the result from memory (Constitution VI).
void _leave(WidgetRef ref, BuildContext context) {
  ref.read(urlCheckServiceProvider.notifier).reset();
  context.go('/home');
}
