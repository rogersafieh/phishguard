// Feature 007, T718: the DEVELOPMENT-ONLY adapter that shows how a hidden
// scam-pattern check would appear as a section of "What the checks found"
// (FR-27), using the app's own section card.
//
// It exists so the card's synthetic-data guarantee (FR-27-11) is exercised by
// a real producer of synthetic evidence. It lives outside `lib/`; nothing in
// the app imports it, and the app's summary has no section for this check
// (Constitution VIII).
//
// Classification is deliberately conservative: a match on a rule is a
// suspicious indicator, never a verified observation, whatever its tier
// (FR-26-04 forbids "verified" wording for this check), and every section it
// builds is marked synthetic so the card always shows the synthetic label.

import 'package:phishguard/domain/scam_intel/types.dart';
import 'package:phishguard/features/evidence/evidence_model.dart';

import 'harness_strings.dart';

/// Builds the preview section for [outcome].
///
/// The three callbacks word the engine's codes exactly as the harness's own
/// result view does, so the two views can never disagree.
CheckSection syntheticEvidenceSection({
  required HarnessStrings strings,
  required ScamCheckOutcome outcome,
  required String Function(UnavailableReason reason) reasonText,
  required String Function(CoverageLimitation limitation) limitationText,
  required String Function(MatchedFeature feature) matchedText,
  required String Function(DateTime date) dateText,
}) {
  final t = strings;
  switch (outcome) {
    case ScamCheckUnavailable(:final reason):
      return CheckSection(
        title: t.evidenceSectionTitle,
        status: CheckStatus.unavailable,
        statusReason: '${reasonText(reason)} ${t.unavailableNote}',
        scope: t.evidenceScope,
      );
    case final ScamCheckReport report:
      final items = <EvidenceItem>[
        for (final f in report.findings)
          EvidenceItem(
            evidenceClass: EvidenceClass.suspiciousIndicator,
            attention: true,
            text: <String>[
              if (f.tier == Tier.campaignEvidence)
                t.tierAExplain(_publisher(f))
              else
                t.tierBExplain(_publisher(f)),
              if (f.campaign case final campaign?)
                _campaignLine(t, campaign),
              '${t.matchedLabel} ${f.matched.map(matchedText).join(', ')}',
            ].join('\n'),
          ),
        // "No documented pattern" only for a COMPLETE check: an incomplete
        // one with no finding found nothing because it did not finish.
        if (report is ScamCheckCompleted && report.noDocumentedPatternFound)
          EvidenceItem(
            evidenceClass: EvidenceClass.limitation,
            text: t.noneBody,
          ),
      ];
      return CheckSection(
        title: t.evidenceSectionTitle,
        status: CheckStatus.done,
        scope: t.evidenceScope,
        groups: <EvidenceGroup>[
          if (items.isNotEmpty) EvidenceGroup(items: items),
        ],
        limitations: <String>[
          for (final l in report.limitations) limitationText(l),
        ],
        note: report is ScamCheckIncomplete ? t.incompleteBody : null,
        provenance: Provenance(
          checkName: t.evidenceSectionTitle,
          ranWhere: t.evidenceRanOnDevice,
          versions: t.packInfo(
            report.pack.packVersion,
            dateText(report.pack.buildDate),
            report.pack.applicableRuleCount,
            report.pack.ruleCount,
          ),
          at: report.time.evaluatedOn,
          synthetic: true,
        ),
      );
  }
}

String _publisher(Finding f) =>
    f.citations.isEmpty ? '' : f.citations.first.publisher;

String _campaignLine(HarnessStrings t, String campaign) =>
    '${t.campaignLabel}: ${t.campaignNames[campaign] ?? t.campaignUnnamed}';
