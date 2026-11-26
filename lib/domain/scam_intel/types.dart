/// Feature 006 (FR-26): the engine's typed results.
///
/// Nothing here carries message text. A finding names the rule, the tier, the
/// features that matched (by kind and by the rule's own label) and its
/// citations; a limitation names a typed reason. `toString` is redacted so a
/// log line or crash report cannot leak anything.
library;

/// The evidentiary tier. Tier C (`similarity_observation`) is RESERVED
/// (D-006-2): it does not exist in the first pack schema.
enum Tier {
  /// Correspondence with an artefact a named source published as part of a
  /// documented campaign. NOT a statement that the message is fraudulent.
  campaignEvidence('campaign_evidence', 'A'),

  /// A match with a combination of features a named source describes as
  /// characteristic of a scam type. NOT a statement that the message is one.
  documentedPattern('documented_pattern', 'B');

  Tier(this.code, this.letter);

  /// The stable code used in packs and records.
  final String code;

  /// The tier letter used in packs.
  final String letter;
}

/// A language of message content the engine can examine. Distinct from the
/// interface languages (Hebrew, English).
/// A language of message content.
enum DetectionLanguage {
  /// Hebrew.
  hebrew,

  /// Arabic.
  arabic,

  /// English (Latin script).
  english,
}

/// The pack code of a [DetectionLanguage].
extension DetectionLanguageCode on DetectionLanguage {
  /// The code used in packs.
  String get code => switch (this) {
    DetectionLanguage.hebrew => 'he',
    DetectionLanguage.arabic => 'ar',
    DetectionLanguage.english => 'en',
  };
}

/// What kind of feature matched (never its content).
enum MatchedKind {
  /// A hostname artefact.
  hostname,

  /// A phone-number artefact.
  phone,

  /// An exact-phrase artefact.
  phrase,

  /// A sourced lexicon.
  lexicon,

  /// A structural feature.
  structural,
}

/// One matched feature. For an artefact, [label] is the rule's own published
/// artefact value; for a lexicon, the lexicon's name; for a structural
/// feature, its name. It is never an excerpt of the message.
final class MatchedFeature {
  /// Creates a matched feature.
  const MatchedFeature(this.kind, this.label);

  /// What matched.
  final MatchedKind kind;

  /// The rule-side label.
  final String label;

  @override
  String toString() => 'MatchedFeature(${kind.name})';
}

/// The citation a finding displays, as text only (D-006-3).
final class Citation {
  /// Creates a citation.
  const Citation({
    required this.sourceId,
    required this.publisher,
    required this.title,
    required this.url,
    required this.publishedOn,
  });

  /// The pack's source id.
  final String sourceId;

  /// The publishing body.
  final String publisher;

  /// The publication's title.
  final String title;

  /// The publication's URL, to be shown as non-clickable text.
  final String url;

  /// The publication date (UTC date).
  final DateTime publishedOn;
}

/// One finding. Transient: never stored.
final class Finding {
  /// Creates a finding.
  const Finding({
    required this.tier,
    required this.ruleId,
    required this.campaign,
    required this.matched,
    required this.citations,
    required this.reviewDue,
    required this.distinguishing,
  });

  /// The tier.
  final Tier tier;

  /// The rule that matched.
  final String ruleId;

  /// The documented campaign, if the rule names one.
  final String? campaign;

  /// The features that matched.
  final List<MatchedFeature> matched;

  /// The sources, in the rule's order.
  final List<Citation> citations;

  /// The rule's review-due date (UTC date).
  final DateTime reviewDue;

  /// Tier B: what separates the pattern from genuine messages.
  final String? distinguishing;

  @override
  String toString() => 'Finding(${tier.code}, $ruleId)';
}

/// Why the check is unavailable. Never "no match".
enum UnavailableReason {
  /// The pack holds no rules.
  emptyPack,

  /// The pack failed its integrity or validation checks.
  invalidPack,

  /// The pack's schema version is not supported.
  unsupportedSchema,

  /// A synthetic pack was loaded in production mode.
  syntheticPackInProduction,

  /// Every rule is past its review-due date.
  allRulesExpired,

  /// The device clock could not be read.
  clockUnavailable,
}

/// Something the check could not examine or apply. The result is still valid,
/// but it must say so.
sealed class CoverageLimitation {
  const CoverageLimitation();
}

/// [count] rules were not applied because their review is overdue.
final class RulesNotApplied extends CoverageLimitation {
  /// Creates the limitation.
  const RulesNotApplied(this.count);

  /// How many rules were skipped.
  final int count;
}

/// The device clock is behind the pack's build date; the build date was used.
final class ClockBehindPackBuild extends CoverageLimitation {
  /// Creates the limitation.
  const ClockBehindPackBuild();
}

/// The message holds Arabic but no applicable rule lists Arabic: it was
/// examined only for language-neutral artefacts.
final class ArabicCoverageLimited extends CoverageLimitation {
  /// Creates the limitation.
  const ArabicCoverageLimited();
}

/// The message holds [language] but no applicable rule lists it.
final class LanguageNotCovered extends CoverageLimitation {
  /// Creates the limitation.
  const LanguageNotCovered(this.language);

  /// The uncovered language.
  final DetectionLanguage language;
}

/// Marks a limitation that means content was SKIPPED or could not be examined.
/// Any such limitation makes the whole analysis INCOMPLETE: the outcome is a
/// [ScamCheckIncomplete], never an ordinary "no documented pattern" result.
abstract interface class IncompleteAnalysis {
  /// Always true: the marker's only job is to be a type.
  bool get skippedContent;
}

/// Link hosts could not be examined: this device has no host parser.
final class HostParserUnavailable extends CoverageLimitation
    implements IncompleteAnalysis {
  /// Creates the limitation.
  const HostParserUnavailable();

  @override
  bool get skippedContent => true;
}

/// The input was longer than the engine's bound and was truncated.
final class InputTruncated extends CoverageLimitation
    implements IncompleteAnalysis {
  /// Creates the limitation.
  const InputTruncated();

  @override
  bool get skippedContent => true;
}

/// More link candidates were present than the engine examines.
final class LinkCandidatesTruncated extends CoverageLimitation
    implements IncompleteAnalysis {
  /// Creates the limitation.
  const LinkCandidatesTruncated();

  @override
  bool get skippedContent => true;
}

/// More phone-number candidates were present than the engine examines.
final class PhoneCandidatesTruncated extends CoverageLimitation
    implements IncompleteAnalysis {
  /// Creates the limitation.
  const PhoneCandidatesTruncated();

  @override
  bool get skippedContent => true;
}

/// One or more over-long tokens were clamped before link, phone and amount
/// extraction, so their tails were not examined.
final class TokensClamped extends CoverageLimitation
    implements IncompleteAnalysis {
  /// Creates the limitation.
  const TokensClamped();

  @override
  bool get skippedContent => true;
}

/// The device clock reads earlier than a trusted lower bound (an earlier
/// reading in this process, or a floor the app supplied); the bound was used.
final class ClockBehindTrustedTime extends CoverageLimitation {
  /// Creates the limitation.
  const ClockBehindTrustedTime();
}

/// The input holds no letters, so only artefact rules could apply.
final class NoExaminableText extends CoverageLimitation {
  /// Creates the limitation.
  const NoExaminableText();
}

/// The pack that was used. Safe to display.
final class PackInfo {
  /// Creates pack info.
  const PackInfo({
    required this.packVersion,
    required this.buildDate,
    required this.synthetic,
    required this.ruleCount,
    required this.applicableRuleCount,
  });

  /// The pack's own version string.
  final String packVersion;

  /// The pack's build date (UTC date).
  final DateTime buildDate;

  /// Whether this is a synthetic (test) pack.
  final bool synthetic;

  /// Rules in the pack.
  final int ruleCount;

  /// Rules applied to this check (not expired).
  final int applicableRuleCount;
}

/// The time the rules were judged against, and how it was obtained.
///
/// An offline, non-persistent engine cannot know the true time. [evaluatedOn]
/// is the LATEST of the device clock, the pack's build date, any trusted floor
/// the app supplied and any earlier reading in this process. A clock set back
/// can therefore only reach back to those lower bounds, never before them; it
/// can still make a rule that expired in reality look live, as long as the
/// rolled-back date is no earlier than every bound. The display layer must show
/// [evaluatedOn] and the pack date so the user can see it.
final class EvaluationTime {
  /// Creates the record.
  const EvaluationTime({
    required this.evaluatedOn,
    required this.deviceClockAccepted,
    required this.earliestRuleExpiry,
  });

  /// The UTC date the rules were judged against.
  final DateTime evaluatedOn;

  /// Whether the device clock itself was the latest bound (no floor applied).
  final bool deviceClockAccepted;

  /// The earliest review-due date among the rules applied.
  final DateTime earliestRuleExpiry;
}

/// The outcome of one check.
sealed class ScamCheckOutcome {
  const ScamCheckOutcome();
}

/// The check could not be made, and says why.
final class ScamCheckUnavailable extends ScamCheckOutcome {
  /// Creates the outcome.
  const ScamCheckUnavailable(this.reason, [this.detail]);

  /// The reason.
  final UnavailableReason reason;

  /// A rule id or field path (never message content), where one helps.
  final String? detail;

  @override
  String toString() => 'ScamCheckUnavailable(${reason.name})';
}

/// A check that ran against a valid pack with at least one applicable rule:
/// either [ScamCheckCompleted] or [ScamCheckIncomplete].
sealed class ScamCheckReport extends ScamCheckOutcome {
  /// Creates a report.
  const ScamCheckReport({
    required this.findings,
    required this.limitations,
    required this.languagesExamined,
    required this.pack,
    required this.time,
  });

  /// Tier A findings first, then tier B, each by rule id.
  final List<Finding> findings;

  /// Everything the check could not examine or apply.
  final List<CoverageLimitation> limitations;

  /// The detection languages present in the message.
  final Set<DetectionLanguage> languagesExamined;

  /// The pack used.
  final PackInfo pack;

  /// The time the rules were judged against.
  final EvaluationTime time;
}

/// The whole message was examined. Findings, or "no documented pattern found"
/// (which is NOT safety; the display layer must say so), plus any coverage
/// limitations that did not skip content.
final class ScamCheckCompleted extends ScamCheckReport {
  /// Creates the outcome.
  const ScamCheckCompleted({
    required super.findings,
    required super.limitations,
    required super.languagesExamined,
    required super.pack,
    required super.time,
  });

  /// Whether no documented pattern was found. This is NOT safety.
  bool get noDocumentedPatternFound => findings.isEmpty;

  @override
  String toString() =>
      'ScamCheckCompleted(findings: ${findings.length}, '
      'limitations: ${limitations.length})';
}

/// Some content was skipped or could not be examined (an extraction or
/// processing bound was exceeded, or no host parser exists). Any findings are
/// real, but the ABSENCE of a finding means nothing: there is deliberately no
/// "no documented pattern" getter here.
final class ScamCheckIncomplete extends ScamCheckReport {
  /// Creates the outcome.
  const ScamCheckIncomplete({
    required super.findings,
    required super.limitations,
    required super.languagesExamined,
    required super.pack,
    required super.time,
  });

  /// The limitations that made the analysis incomplete.
  List<CoverageLimitation> get incompleteReasons => [
    for (final l in limitations)
      if (l is IncompleteAnalysis) l,
  ];

  @override
  String toString() =>
      'ScamCheckIncomplete(findings: ${findings.length}, '
      'reasons: ${incompleteReasons.length})';
}
