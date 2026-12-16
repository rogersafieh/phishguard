/// Masking applied to every free-text field before a report is saved
/// (Feature 012, research R5).
///
/// The constitution forbids user-submitted hostnames and URLs in any database
/// record and requires masked evidence (Constitution VI, "Logging"). The
/// model's reasons may quote the message, so masking covers all saved text,
/// not only evidence snippets.
library;

import 'package:phishguard/core/utils/redact.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';
import 'package:phishguard/domain/history/saved_report.dart';

/// Placeholder that replaces a link or hostname in saved text. The screens
/// render it as a localised word ("קישור" / "link").
const String kLinkPlaceholder = '⟦link⟧';

final RegExp _url = RegExp(
  r'(?:[a-zA-Z][a-zA-Z0-9+.-]*://|www\.)[^\s<>"״׳]+',
  caseSensitive: false,
);

// A bare hostname: one or more labels followed by a letters-only TLD of 2+
// characters, optionally with a path. Requires a dot between labels, so
// ordinary words are left alone.
final RegExp _host = RegExp(
  r'\b(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,24}\b(?:/[^\s<>"]*)?',
);

/// Masks links, hostnames, emails, phone numbers and digit runs in [input].
String maskForHistory(String input) {
  // Emails first, so their domain is not taken for a bare hostname. The
  // masked email keeps its domain; replace that too, since it is an address.
  var out = maskEmail(input).replaceAllMapped(
    RegExp(r'\*\*\*@[A-Za-z0-9.-]+\.[A-Za-z]+'),
    (_) => '***@***',
  );
  out = out.replaceAll(_url, kLinkPlaceholder);
  out = out.replaceAll(_host, kLinkPlaceholder);
  out = maskPhone(out);
  out = maskDigits(out);
  return out;
}

/// Builds the record kept in the history from a completed [report].
///
/// Drops the request id and every hostname; keeps only the structural link
/// flags. Every free-text field passes through [maskForHistory].
SavedReport savedReportFromRiskReport(
  RiskReport report,
  InputKind kind, {
  required String id,
}) {
  final signals = <String>{
    for (final url in report.urlFindings) ...url.flags,
  }.toList(growable: false)..sort();
  return SavedReport(
    id: id,
    checkedAt: report.analyzedAt,
    inputKind: kind,
    riskLevel: report.riskLevel,
    reasons: report.reasons
        .map(
          (r) => SavedFinding(
            category: r.category,
            text: maskForHistory(r.text),
            maskedEvidence: r.evidenceSnippet == null
                ? null
                : truncateSnippet(
                    maskForHistory(r.evidenceSnippet!),
                    kMaxEvidenceSnippetLength,
                  ),
          ),
        )
        .toList(growable: false),
    recommendedActions: report.recommendedActions
        .map(maskForHistory)
        .toList(growable: false),
    limitations: report.limitations.map(maskForHistory).toList(growable: false),
    linkSignals: signals,
    modelVersion: report.modelVersion,
    policyVersion: report.policyVersion,
  );
}
