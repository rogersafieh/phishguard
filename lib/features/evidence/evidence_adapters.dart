/// FR-27: pure adapters from the results the app already holds to
/// [CheckSection]s.
///
/// No I/O and no state. Each adapter takes the localisations and a typed
/// input, so every mapping is unit-testable in both languages. The mappings
/// follow `specs/007-evidence-summary/research.md`:
///  - R4: the link-check evidence kinds become classes;
///  - R5: the AI analysis's level, reasons and limitations, with the level
///    kept inside the AI section only (FR-27-05);
///  - R6: every [AppError] becomes a reason and an honest retry offer.
library;

import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';
import 'package:phishguard/domain/urlcheck/url_check_result.dart';
import 'package:phishguard/features/evidence/evidence_model.dart';
import 'package:phishguard/features/linkcheck/evidence_strings.dart';
import 'package:phishguard/l10n/app_localizations.dart';

// --- inputs ------------------------------------------------------------------

/// The AI analysis, as the summary sees it for its text.
sealed class AiCheckInput {
  const AiCheckInput();
}

/// The AI analysis has not run on this text.
final class AiNotRun extends AiCheckInput {
  /// Creates the input; [cancelled] when a run was cancelled.
  const AiNotRun({this.cancelled = false});

  /// Whether a run on this text was cancelled.
  final bool cancelled;
}

/// The AI analysis is in flight.
final class AiRunning extends AiCheckInput {
  /// Creates the input.
  const AiRunning();
}

/// The AI analysis completed.
final class AiDone extends AiCheckInput {
  /// Creates the input; [edited] when the sent text differs from the
  /// summary's text.
  const AiDone(this.report, {this.edited = false});

  /// The validated report.
  final RiskReport report;

  /// Whether the user edited the text before sending it.
  final bool edited;
}

/// The AI analysis failed.
final class AiFailed extends AiCheckInput {
  /// Creates the input.
  const AiFailed(this.error);

  /// The failure.
  final AppError error;
}

/// The link check, as the summary sees it for its text.
sealed class LinkCheckInput {
  const LinkCheckInput();
}

/// The text has no web address the app can find: nothing to check.
final class LinkNoAddress extends LinkCheckInput {
  /// Creates the input.
  const LinkNoAddress();
}

/// The link check has not run on this text.
final class LinkNotRun extends LinkCheckInput {
  /// Creates the input; [cancelled] when a run was cancelled.
  const LinkNotRun({this.cancelled = false});

  /// Whether a run on this text was cancelled.
  final bool cancelled;
}

/// The link check is in flight.
final class LinkRunning extends LinkCheckInput {
  /// Creates the input.
  const LinkRunning();
}

/// The link check completed.
final class LinkDone extends LinkCheckInput {
  /// Creates the input. [sentAddresses] is the number of addresses the
  /// summary sent; `null` when the user sent their own text from "Check a
  /// link".
  const LinkDone(this.result, {this.sentAddresses});

  /// The findings.
  final UrlCheckResult result;

  /// How many addresses the summary sent, or null.
  final int? sentAddresses;
}

/// The link check failed.
final class LinkFailed extends LinkCheckInput {
  /// Creates the input.
  const LinkFailed(this.error);

  /// The failure.
  final AppError error;
}

/// What limits running a check right now.
final class RunContext {
  /// Creates the context.
  const RunContext({this.offline = false, this.busy = false});

  /// The device is offline.
  final bool offline;

  /// Another attempt of the same service is in flight.
  final bool busy;
}

// --- shared ------------------------------------------------------------------

/// Formats a check time on the device clock, as the report screen does.
String formatCheckTime(DateTime at) {
  final local = at.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(local.day)}.${two(local.month)}.${local.year} '
      '${two(local.hour)}:${two(local.minute)}';
}

/// The offer for a check that has not run, given what limits it now.
RunOffer _offer(
  AppLocalizations l10n,
  RunContext context, {
  bool retry = false,
}) {
  if (context.offline) return RunBlocked(l10n.evidenceRunOffline);
  if (context.busy) return RunBlocked(l10n.evidenceRunBusy);
  return retry ? const RetryAvailable() : const RunAvailable();
}

/// Research R6: whether a retry of [error] can succeed. A server without an
/// AI key, a rate limit and a refusal will answer the same way again.
bool _retryable(AppError error) => switch (error) {
  NotConfiguredError() || RateLimitedError() || RefusedError() => false,
  _ => true,
};

/// The reason shown for a failed check; switches on the variant, never on a
/// server message (Constitution III).
String failureReason(AppLocalizations l10n, AppError error, CheckKind kind) {
  return switch (error) {
    NotConfiguredError() =>
      kind == CheckKind.aiAnalysis
          ? l10n.evidenceAiNotConfigured
          : l10n.failureNotConfigured,
    NetworkError() => l10n.failureNetwork,
    TimeoutError() => l10n.failureTimeout,
    SchemaInvalidError() => l10n.failureSchemaInvalid,
    RefusedError() => l10n.failureRefused,
    UpstreamError() => l10n.failureUpstream,
    RateLimitedError(:final retryAfter) =>
      retryAfter == null
          ? l10n.failureRateLimited
          : l10n.failureRateLimitedWithWait(
              (retryAfter.inSeconds / 60).ceil().clamp(1, 1 << 30),
            ),
    UnauthorizedError() => l10n.failureUnauthorized,
    BadRequestError() => l10n.failureBadRequest,
    CancelledError() => l10n.evidenceCancelledBody,
    InternalError() => l10n.failureInternal,
  };
}

// --- AI analysis (FR-02) -----------------------------------------------------

/// The AI reason category in words.
String aiCategoryText(AppLocalizations l10n, String category) {
  return switch (category) {
    'urgency' => l10n.evidenceAiCategoryUrgency,
    'credential_request' => l10n.evidenceAiCategoryCredential,
    'impersonation' => l10n.evidenceAiCategoryImpersonation,
    'url_structure' => l10n.evidenceAiCategoryUrl,
    'payment_request' => l10n.evidenceAiCategoryPayment,
    _ => l10n.evidenceAiCategoryOther,
  };
}

/// The AI analysis section (research R5, R6).
CheckSection aiSection(
  AppLocalizations l10n,
  AiCheckInput input, {
  RunContext context = const RunContext(),
}) {
  final title = l10n.evidenceCheckAi;
  final scope = l10n.evidenceScopeAi;
  switch (input) {
    case AiNotRun(:final cancelled):
      return CheckSection(
        kind: CheckKind.aiAnalysis,
        title: title,
        status: CheckStatus.notPerformed,
        statusReason: cancelled
            ? l10n.evidenceCancelledBody
            : l10n.evidenceNotPerformedBody,
        scope: scope,
        run: _offer(l10n, context),
      );
    case AiRunning():
      return CheckSection(
        kind: CheckKind.aiAnalysis,
        title: title,
        status: CheckStatus.running,
        statusReason: l10n.evidenceRunningBody,
        scope: scope,
      );
    case AiFailed(:final error) when error is CancelledError:
      return aiSection(l10n, const AiNotRun(cancelled: true), context: context);
    case AiFailed(:final error):
      return CheckSection(
        kind: CheckKind.aiAnalysis,
        title: title,
        status: CheckStatus.unavailable,
        statusReason: failureReason(l10n, error, CheckKind.aiAnalysis),
        scope: scope,
        run: _retryable(error)
            ? _offer(l10n, context, retry: true)
            : const NoRun(),
      );
    case AiDone(:final report, :final edited):
      final items = <EvidenceItem>[
        for (final reason in report.reasons)
          EvidenceItem(
            evidenceClass: EvidenceClass.aiAssessment,
            // The category word, then the model's own sentence. The
            // evidence snippet is never shown: the default view does not
            // echo the message (FR-007).
            // The model's sentence is isolated so it keeps its own direction
            // inside the interface-language line (Feature 010).
            text: '${aiCategoryText(l10n, reason.category)}: '
                '${bidiIsolateContent(reason.text)}',
          ),
        for (final finding in report.urlFindings)
          EvidenceItem(
            evidenceClass: EvidenceClass.aiAssessment,
            text: finding.flags.isEmpty
                ? l10n.evidenceAiAddressNoted
                : '${l10n.evidenceAiAddressNoted} '
                      '(${l10n.reportUrlFlagsLabel}: '
                      '${finding.flags.join(', ')})',
            value: finding.host,
          ),
      ];
      return CheckSection(
        kind: CheckKind.aiAnalysis,
        title: title,
        status: CheckStatus.done,
        scope: scope,
        aiLevel: report.riskLevel,
        groups: <EvidenceGroup>[
          if (items.isNotEmpty) EvidenceGroup(items: items),
        ],
        limitations: <String>[
          for (final limitation in report.limitations)
            bidiIsolateContent(limitation),
        ],
        provenance: Provenance(
          checkName: title,
          ranWhere: l10n.evidenceRanAiServer,
          versions: l10n.evidenceVersionsAi(
            report.modelVersion,
            report.policyVersion,
          ),
          at: report.analyzedAt,
          sent: l10n.evidenceSentAiText,
        ),
        note: edited ? l10n.evidenceAiEditedNote : null,
      );
  }
}

// --- link structure check (FR-24) --------------------------------------------

/// Research R4: the class of a link-check finding.
EvidenceClass classOf(UrlEvidenceKind kind) => switch (kind) {
  UrlEvidenceKind.observation ||
  UrlEvidenceKind.attribution ||
  UrlEvidenceKind.verifiedMalicious => EvidenceClass.verifiedObservation,
  UrlEvidenceKind.suspiciousIndicator => EvidenceClass.suspiciousIndicator,
  UrlEvidenceKind.limitation ||
  UrlEvidenceKind.unknown ||
  UrlEvidenceKind.unrecognised => EvidenceClass.limitation,
};

EvidenceItem _itemFor(AppLocalizations l10n, UrlFindingItem finding) {
  final cls = classOf(finding.kind);
  return EvidenceItem(
    evidenceClass: cls,
    text: evidenceText(l10n, finding),
    attention:
        finding.kind == UrlEvidenceKind.suspiciousIndicator ||
        finding.kind == UrlEvidenceKind.verifiedMalicious,
  );
}

/// Orders a link's items: attention first, then facts, then gaps.
int _rank(EvidenceItem item) {
  if (item.attention) return 0;
  return switch (item.evidenceClass) {
    EvidenceClass.verifiedObservation => 1,
    EvidenceClass.aiAssessment => 1,
    EvidenceClass.suspiciousIndicator => 0,
    EvidenceClass.limitation => 2,
  };
}

/// The link structure check section (research R4, R6).
CheckSection linkSection(
  AppLocalizations l10n,
  LinkCheckInput input, {
  RunContext context = const RunContext(),
}) {
  final title = l10n.evidenceCheckLink;
  final scope = l10n.evidenceScopeLink;
  switch (input) {
    case LinkNoAddress():
      return CheckSection(
        kind: CheckKind.linkStructure,
        title: title,
        status: CheckStatus.notApplicable,
        statusReason: l10n.evidenceLinkNoAddress,
        scope: scope,
      );
    case LinkNotRun(:final cancelled):
      return CheckSection(
        kind: CheckKind.linkStructure,
        title: title,
        status: CheckStatus.notPerformed,
        statusReason: cancelled
            ? l10n.evidenceCancelledBody
            : l10n.evidenceNotPerformedBody,
        scope: scope,
        run: _offer(l10n, context),
      );
    case LinkRunning():
      return CheckSection(
        kind: CheckKind.linkStructure,
        title: title,
        status: CheckStatus.running,
        statusReason: l10n.evidenceRunningBody,
        scope: scope,
      );
    case LinkFailed(:final error) when error is CancelledError:
      return linkSection(
        l10n,
        const LinkNotRun(cancelled: true),
        context: context,
      );
    case LinkFailed(:final error):
      return CheckSection(
        kind: CheckKind.linkStructure,
        title: title,
        status: CheckStatus.unavailable,
        statusReason: failureReason(l10n, error, CheckKind.linkStructure),
        scope: scope,
        run: _retryable(error)
            ? _offer(l10n, context, retry: true)
            : const NoRun(),
      );
    case LinkDone(:final result, :final sentAddresses):
      final several = result.urls.length > 1;
      final groups = <EvidenceGroup>[
        for (final url in result.urls)
          EvidenceGroup(
            heading: several ? l10n.linkResultUrlHeading(url.index + 1) : null,
            items: <EvidenceItem>[
              if (url.registrableDomain case final domain?)
                EvidenceItem(
                  evidenceClass: EvidenceClass.verifiedObservation,
                  text: l10n.evidenceLinkLeadsTo,
                  value: domain,
                )
              else
                EvidenceItem(
                  evidenceClass: EvidenceClass.limitation,
                  text: l10n.linkResultDomainUnknown,
                  value: url.host,
                ),
              ...[for (final finding in url.findings) _itemFor(l10n, finding)]
                ..sort((a, b) => _rank(a).compareTo(_rank(b))),
            ],
          ),
        if (result.messageFindings.isNotEmpty)
          EvidenceGroup(
            heading: l10n.linkResultMessageFindingsHeading,
            items: <EvidenceItem>[
              for (final finding in result.messageFindings)
                _itemFor(l10n, finding),
            ],
          ),
      ];
      return CheckSection(
        kind: CheckKind.linkStructure,
        title: title,
        status: CheckStatus.done,
        scope: scope,
        groups: groups,
        limitations: <String>[
          // No usable address is a limitation, never a clean result.
          if (result.foundNoUrl) l10n.linkResultNoUrlBody,
          l10n.linkResultRegistryInactiveNotice,
          l10n.linkResultNotVerdictNotice,
        ],
        provenance: Provenance(
          checkName: title,
          ranWhere: l10n.evidenceRanLinkServer,
          versions: l10n.evidenceVersionsLink(
            result.engineVersion,
            result.policyVersion,
          ),
          at: result.checkedAt,
          sent: sentAddresses == null
              ? l10n.evidenceSentLinkText
              : l10n.evidenceSentAddresses(sentAddresses),
        ),
      );
  }
}
