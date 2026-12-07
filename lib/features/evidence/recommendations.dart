/// FR-27-08: practical next steps, each resting on evidence the summary
/// shows.
///
/// Deterministic and pure: the same results give the same steps, in the
/// same order. The rules are in `specs/007-evidence-summary/research.md` R7.
///  - Independent verification is always first (PRD result definition).
///  - Every other step names the finding it rests on, by check.
///  - The AI analysis's own advice is listed as the AI's, never merged into
///    the deterministic steps.
///  - Nothing here states or implies that a message is safe: when no check
///    found anything, the last step says so as a limitation.
library;

import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';
import 'package:phishguard/domain/urlcheck/url_check_result.dart';
import 'package:phishguard/features/evidence/evidence_adapters.dart';
import 'package:phishguard/features/evidence/evidence_model.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The level in words, for a basis line.
String _levelWord(AppLocalizations l10n, RiskLevel level) => switch (level) {
  RiskLevel.low => l10n.riskLevelLow,
  RiskLevel.medium => l10n.riskLevelMedium,
  RiskLevel.high => l10n.riskLevelHigh,
  RiskLevel.unknown => l10n.riskLevelUnknown,
};

/// The recommendations for a completed AI report and/or link result. Either
/// may be null when that check has not completed.
List<Recommendation> recommendationsFor(
  AppLocalizations l10n, {
  RiskReport? ai,
  UrlCheckResult? link,
}) {
  final out = <Recommendation>[
    Recommendation(
      text: l10n.evidenceRecVerify,
      basis: <String>[l10n.evidenceBasisAlways],
    ),
  ];

  // --- what the evidence says ---------------------------------------------
  final linkFindings = <UrlFindingItem>[
    if (link != null) ...[
      for (final url in link.urls) ...url.findings,
      ...link.messageFindings,
    ],
  ];
  bool hasCode(UrlEvidenceCode code) =>
      linkFindings.any((finding) => finding.code == code);
  final attention = linkFindings
      .where(
        (finding) =>
            finding.kind == UrlEvidenceKind.suspiciousIndicator ||
            finding.kind == UrlEvidenceKind.verifiedMalicious,
      )
      .length;
  final aiLevel = ai?.riskLevel;
  final aiConcern = aiLevel == RiskLevel.high || aiLevel == RiskLevel.medium;
  final categories = <String>{
    if (ai != null)
      for (final reason in ai.reasons) reason.category,
  };

  // --- don't open the link ------------------------------------------------
  final hasLink =
      (link != null && link.urls.isNotEmpty) ||
      (ai != null && ai.urlFindings.isNotEmpty);
  if (hasLink && (attention > 0 || aiConcern)) {
    out.add(
      Recommendation(
        text: l10n.evidenceRecDontOpen,
        basis: <String>[
          if (attention > 0) l10n.evidenceBasisLinkIndicators(attention),
          if (aiConcern) l10n.evidenceBasisAiLevel(_levelWord(l10n, aiLevel!)),
        ],
      ),
    );
  }

  if (hasCode(UrlEvidenceCode.shortenedLink)) {
    out.add(
      Recommendation(
        text: l10n.evidenceRecShortened,
        basis: <String>[l10n.evidenceBasisLinkShortened],
      ),
    );
  }

  if (hasCode(UrlEvidenceCode.insecureScheme)) {
    out.add(
      Recommendation(
        text: l10n.evidenceRecInsecure,
        basis: <String>[l10n.evidenceBasisLinkInsecure],
      ),
    );
  }

  if (link != null) {
    // One step per distinct registered domain, in the order found.
    final domains = <String>{
      for (final url in link.urls) ?url.registrableDomain,
    };
    for (final domain in domains) {
      out.add(
        Recommendation(
          text: l10n.evidenceRecRealDomain(bidiIsolateHost(domain)),
          basis: <String>[l10n.evidenceBasisLinkDomain],
        ),
      );
    }
  }

  // --- what the AI analysis noticed ---------------------------------------
  if (categories.contains('credential_request')) {
    out.add(
      Recommendation(
        text: l10n.evidenceRecNeverShare,
        basis: <String>[
          l10n.evidenceBasisAiReason(
            aiCategoryText(l10n, 'credential_request'),
          ),
        ],
      ),
    );
  }
  if (categories.contains('payment_request')) {
    out.add(
      Recommendation(
        text: l10n.evidenceRecDontPay,
        basis: <String>[
          l10n.evidenceBasisAiReason(aiCategoryText(l10n, 'payment_request')),
        ],
      ),
    );
  }
  if (categories.contains('urgency')) {
    out.add(
      Recommendation(
        text: l10n.evidenceRecSlowDown,
        basis: <String>[
          l10n.evidenceBasisAiReason(aiCategoryText(l10n, 'urgency')),
        ],
      ),
    );
  }

  // --- the AI analysis's own advice, under its name -----------------------
  if (ai != null) {
    for (final action in ai.recommendedActions) {
      out.add(
        Recommendation(
          text: action,
          basis: <String>[l10n.evidenceBasisAiAdvice],
          fromAi: true,
        ),
      );
    }
  }

  // --- nothing found is not nothing there ---------------------------------
  final nothingNeedsAttention =
      attention == 0 &&
      !aiConcern &&
      !categories.any(
        (c) =>
            c == 'credential_request' ||
            c == 'payment_request' ||
            c == 'urgency',
      );
  if (nothingNeedsAttention) {
    out.add(
      Recommendation(
        text: l10n.evidenceRecNothingFound,
        basis: <String>[l10n.evidenceBasisNoFinding],
      ),
    );
  }
  return out;
}
