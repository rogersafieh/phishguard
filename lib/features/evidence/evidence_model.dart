/// FR-27 (PRD Amendment 005): the view model of "What the checks found".
///
/// Display-ready, in memory only, never persisted (FR-27-12). There is
/// deliberately **no** field for an overall level, score or verdict
/// (FR-27-05): each check speaks only in its own [CheckSection], and the AI
/// level lives only on the AI section ([CheckSection.aiLevel]).
///
/// Field rules are in `specs/007-evidence-summary/data-model.md`.
library;

import 'package:phishguard/domain/analysis/risk_level.dart';

/// The released checks a summary can hold.
///
/// Only checks that are themselves released appear here. Checks that are not
/// approved for release have no value (FR-27-10, Constitution VIII).
enum CheckKind {
  /// The AI message analysis (FR-02).
  aiAnalysis,

  /// The AI-free link structure check (FR-24).
  linkStructure,
}

/// The one status a section is in (FR-27-02).
enum CheckStatus {
  /// The check ran and its evidence is shown.
  done,

  /// The check is in flight.
  running,

  /// The check has not run on this text. Never a clean result.
  notPerformed,

  /// The check could not run or did not complete; always with a reason.
  unavailable,

  /// The check has nothing to examine in this text; always with a reason.
  notApplicable,
}

/// The class every evidence item carries (FR-27-03).
enum EvidenceClass {
  /// A fact the check established deterministically.
  verifiedObservation,

  /// A judgement made by the AI model.
  aiAssessment,

  /// A sign that warrants attention. Not proof.
  suspiciousIndicator,

  /// Something the check could not establish.
  limitation,
}

/// One piece of evidence.
final class EvidenceItem {
  /// Creates an evidence item.
  const EvidenceItem({
    required this.evidenceClass,
    required this.text,
    this.value,
    this.attention = false,
  });

  /// The class (`data-model.md`: EvidenceItem.evidenceClass).
  final EvidenceClass evidenceClass;

  /// What the evidence says, localised.
  final String text;

  /// A host or domain the item is about. Rendered as inert, bidi-isolated
  /// text, never as a link (`data-model.md`: EvidenceItem.value; FR-27-13).
  final String? value;

  /// Whether the item needs the user's attention.
  final bool attention;
}

/// A titled run of evidence items, such as the findings for one link.
final class EvidenceGroup {
  /// Creates a group.
  const EvidenceGroup({required this.items, this.heading});

  /// The group's heading, if the section has more than one group.
  final String? heading;

  /// The items, in display order.
  final List<EvidenceItem> items;
}

/// Where a section's evidence came from (FR-27-04).
final class Provenance {
  /// Creates provenance.
  const Provenance({
    required this.checkName,
    required this.ranWhere,
    required this.versions,
    this.at,
    this.sent,
    this.synthetic = false,
  });

  /// The check's name.
  final String checkName;

  /// Where it ran (device or server, and through which provider).
  final String ranWhere;

  /// The engine or model version, and the policy version.
  final String versions;

  /// When the check ran.
  final DateTime? at;

  /// What was transmitted for the check, if anything.
  final String? sent;

  /// True only for development sections built from synthetic data. A
  /// synthetic section always shows the synthetic label (FR-27-11;
  /// `data-model.md`: Provenance.synthetic).
  final bool synthetic;
}

/// What the summary offers for a section.
sealed class RunOffer {
  const RunOffer();
}

/// Nothing to offer: the check is done, running, not applicable, or cannot
/// succeed on a retry.
final class NoRun extends RunOffer {
  /// Creates the offer.
  const NoRun();
}

/// The check can be run (first time).
final class RunAvailable extends RunOffer {
  /// Creates the offer.
  const RunAvailable();
}

/// The check failed and can be tried again, with a new consent.
final class RetryAvailable extends RunOffer {
  /// Creates the offer.
  const RetryAvailable();
}

/// The check could run but not now; [reason] says why.
final class RunBlocked extends RunOffer {
  /// Creates the offer.
  const RunBlocked(this.reason);

  /// Why it cannot run now (offline, another check in flight).
  final String reason;
}

/// One check's part of the summary.
final class CheckSection {
  /// Creates a section.
  ///
  /// The data-model rules are asserted: a level only on the AI section,
  /// provenance when done, a reason when unavailable or not applicable.
  CheckSection({
    required this.title,
    required this.status,
    required this.scope,
    this.kind,
    this.statusReason,
    this.aiLevel,
    this.groups = const <EvidenceGroup>[],
    this.limitations = const <String>[],
    this.provenance,
    this.run = const NoRun(),
    this.note,
  }) : assert(
         aiLevel == null ||
             (kind == CheckKind.aiAnalysis && status == CheckStatus.done),
         'a level belongs to a completed AI analysis only (FR-27-05)',
       ),
       assert(
         status != CheckStatus.done || provenance != null,
         'a completed check shows its provenance (FR-27-04)',
       ),
       assert(
         (status != CheckStatus.unavailable &&
                 status != CheckStatus.notApplicable) ||
             statusReason != null,
         'unavailable and not applicable carry a reason (FR-27-02)',
       );

  /// The released check, or `null` for a development-only section.
  final CheckKind? kind;

  /// The check's name.
  final String title;

  /// The one status (`data-model.md`: CheckSection.status).
  final CheckStatus status;

  /// Why the section has this status (`data-model.md`:
  /// CheckSection.statusReason).
  final String? statusReason;

  /// What the check examines and does not examine.
  final String scope;

  /// The AI analysis's own level. Only on a completed AI section
  /// (`data-model.md`: CheckSection.aiLevel).
  final RiskLevel? aiLevel;

  /// The evidence, empty unless done.
  final List<EvidenceGroup> groups;

  /// The check's limitations.
  final List<String> limitations;

  /// Where the evidence came from; required when done.
  final Provenance? provenance;

  /// What the summary offers for this check.
  final RunOffer run;

  /// A note about the evidence, such as "the AI analysed the edited text".
  final String? note;
}

/// A practical next step and the evidence it rests on (FR-27-08).
final class Recommendation {
  /// Creates a recommendation.
  Recommendation({required this.text, required this.basis, this.fromAi = false})
    : assert(basis.isNotEmpty, 'a recommendation names its basis');

  /// What to do.
  final String text;

  /// The evidence it rests on, one entry per finding
  /// (`data-model.md`: Recommendation.basis).
  final List<String> basis;

  /// Whether this is the AI analysis's own advice, listed under its name.
  final bool fromAi;
}

/// The whole summary. No field for an overall verdict (FR-27-05).
final class EvidenceSummary {
  /// Creates a summary.
  const EvidenceSummary({
    required this.sections,
    required this.recommendations,
  });

  /// One section per released check: AI analysis, then link structure.
  final List<CheckSection> sections;

  /// The recommendations, independent verification first.
  final List<Recommendation> recommendations;
}
