/// Feature 006 (FR-26): the deterministic, on-device scam-pattern engine.
///
/// No network, no storage, no AI, no logging, no telemetry. The engine knows
/// nothing about any campaign: all knowledge comes from the validated pack.
/// It is NOT wired to any screen (FR-26-18; Constitution VIII).
///
/// TIME. An offline engine that stores nothing cannot know the true time. The
/// rules are judged against the LATEST of: the device clock, the pack's build
/// date, any trusted floors the app supplies (for example the app's own
/// install or update time, which the operating system keeps), and the latest
/// time this engine instance has already seen. That stops a rollback from
/// reaching back before those bounds, and stops it going backwards within a
/// session. It does NOT stop a user, or anything that controls the device
/// clock, from setting it to any date that is later than every bound and
/// before a rule's review-due date. In a fresh process that can make a rule
/// that has really expired look live, and repeating the rollback in each new
/// process keeps it live INDEFINITELY in real time. The 180-day review cap
/// limits how long a rule is valid by its own dates, not how long a rolled-back
/// clock can keep it active. What ends the effect is a newer app build (its
/// pack build date and any trusted floor the app supplies rise). Removing the
/// risk needs a network time check or stored state, both out of scope. The
/// result carries the date used so the display layer can show it. See plan §5a.
library;

import 'package:phishguard/domain/intel/hostname/whatwg_host_parser.dart';
import 'package:phishguard/domain/scam_intel/features.dart';
import 'package:phishguard/domain/scam_intel/normalise.dart';
import 'package:phishguard/domain/scam_intel/pack.dart';
import 'package:phishguard/domain/scam_intel/types.dart';

/// Runs checks against one loaded (or failed) pack.
final class ScamIntelEngine {
  /// Creates an engine.
  ///
  /// [clock] defaults to the device clock. The host parser is null where no
  /// WHATWG host parser exists (hostnames then cannot be examined, and the
  /// result says so). [trustedTimeFloors] are lower bounds on the true time
  /// that the caller
  /// can vouch for; the engine never judges rules against an earlier date.
  ScamIntelEngine(
    this.pack, {
    this._hostParser,
    DateTime Function()? clock,
    List<DateTime> trustedTimeFloors = const [],
  }) : _clock = clock ?? DateTime.now,
       _floors = List.unmodifiable(trustedTimeFloors);

  /// The pack result this engine was built on.
  final PackLoadResult pack;
  final WhatwgHostParser? _hostParser;
  final DateTime Function() _clock;
  final List<DateTime> _floors;

  /// The latest time judged by this instance. In memory only, never persisted,
  /// never derived from a message: it only stops the clock going backwards
  /// within one process.
  DateTime? _highWater;

  /// Checks [text] (the content of the input field). Never throws.
  ScamCheckOutcome check(String text) {
    final loaded = pack;
    if (loaded is PackLoadFailure) {
      return ScamCheckUnavailable(_reasonFor(loaded.problem), loaded.detail);
    }
    final rulePack = (loaded as LoadedPack).pack;
    if (rulePack.rules.isEmpty) {
      return const ScamCheckUnavailable(UnavailableReason.emptyPack);
    }

    final DateTime now;
    try {
      now = _clock().toUtc();
    } on Object {
      return const ScamCheckUnavailable(UnavailableReason.clockUnavailable);
    }
    final limitations = <CoverageLimitation>[];
    final (effective, deviceAccepted) = _judgementTime(
      now,
      rulePack,
      limitations,
    );
    final today = DateTime.utc(effective.year, effective.month, effective.day);
    final applicable = [
      for (final r in rulePack.rules)
        if (!today.isAfter(r.reviewDue)) r,
    ];
    if (applicable.isEmpty) {
      return const ScamCheckUnavailable(UnavailableReason.allRulesExpired);
    }
    final expired = rulePack.rules.length - applicable.length;
    if (expired > 0) limitations.add(RulesNotApplied(expired));

    final (bounded, truncated) = boundInput(text);
    if (truncated) limitations.add(const InputTruncated());
    final normalised = normaliseForMatching(bounded);
    final features = extractFeatures(bounded, normalised, _hostParser);

    if (features.linkCandidatesTruncated) {
      limitations.add(const LinkCandidatesTruncated());
    }
    if (features.phoneRunsTruncated) {
      limitations.add(const PhoneCandidatesTruncated());
    }
    if (features.tokensClamped) limitations.add(const TokensClamped());
    if (features.linkCandidates > 0 && !features.hostParserAvailable) {
      limitations.add(const HostParserUnavailable());
    }
    if (features.languages.isEmpty) limitations.add(const NoExaminableText());
    final covered = <String>{for (final r in applicable) ...r.languages};
    for (final lang in features.languages) {
      if (covered.contains(lang.code)) continue;
      limitations.add(
        lang == DetectionLanguage.arabic
            ? const ArabicCoverageLimited()
            : LanguageNotCovered(lang),
      );
    }

    final cache = _MatchCache(normalised, bounded, features, rulePack);
    final findings = <Finding>[];
    for (final rule in applicable) {
      final matched = _evaluate(rule, features, cache);
      if (matched == null) continue;
      findings.add(
        Finding(
          tier: rule.tier,
          ruleId: rule.id,
          campaign: rule.campaign,
          matched: matched,
          citations: [
            for (final id in rule.sourceIds)
              Citation(
                sourceId: id,
                publisher: rulePack.sources[id]!.publisher,
                title: rulePack.sources[id]!.title,
                url: rulePack.sources[id]!.url,
                publishedOn: rulePack.sources[id]!.publishedOn,
              ),
          ],
          reviewDue: rule.reviewDue,
          distinguishing: rule.distinguishing,
        ),
      );
    }
    findings.sort((a, b) {
      final t = a.tier.index.compareTo(b.tier.index);
      return t != 0 ? t : a.ruleId.compareTo(b.ruleId);
    });

    final earliest = applicable
        .map((r) => r.reviewDue)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final info = PackInfo(
      packVersion: rulePack.packVersion,
      buildDate: rulePack.buildDate,
      synthetic: rulePack.synthetic,
      ruleCount: rulePack.rules.length,
      applicableRuleCount: applicable.length,
    );
    final time = EvaluationTime(
      evaluatedOn: today,
      deviceClockAccepted: deviceAccepted,
      earliestRuleExpiry: earliest,
    );
    // Anything that skipped or could not examine content makes the analysis
    // INCOMPLETE: never an ordinary no-match.
    final incomplete = limitations.any((l) => l is IncompleteAnalysis);
    return incomplete
        ? ScamCheckIncomplete(
            findings: findings,
            limitations: limitations,
            languagesExamined: features.languages,
            pack: info,
            time: time,
          )
        : ScamCheckCompleted(
            findings: findings,
            limitations: limitations,
            languagesExamined: features.languages,
            pack: info,
            time: time,
          );
  }

  /// The latest of the device clock and every lower bound. Returns the time
  /// and whether the device clock itself was the latest.
  (DateTime, bool) _judgementTime(
    DateTime now,
    RulePack rulePack,
    List<CoverageLimitation> limitations,
  ) {
    var effective = now;
    var behindBuild = false;
    var behindTrusted = false;
    if (now.isBefore(rulePack.buildDate)) {
      effective = rulePack.buildDate;
      behindBuild = true;
    }
    for (final floor in _floors) {
      final f = floor.toUtc();
      if (f.isAfter(effective)) {
        effective = f;
        behindTrusted = true;
      }
    }
    final high = _highWater;
    if (high != null && high.isAfter(effective)) {
      effective = high;
      behindTrusted = true;
    }
    if (behindBuild) limitations.add(const ClockBehindPackBuild());
    if (behindTrusted) limitations.add(const ClockBehindTrustedTime());
    _highWater = effective;
    return (effective, !behindBuild && !behindTrusted);
  }

  UnavailableReason _reasonFor(PackProblem p) => switch (p) {
    PackProblem.emptyPack => UnavailableReason.emptyPack,
    PackProblem.unsupportedSchema => UnavailableReason.unsupportedSchema,
    PackProblem.syntheticPackInProduction =>
      UnavailableReason.syntheticPackInProduction,
    _ => UnavailableReason.invalidPack,
  };
}

/// Per-check caches: each lexicon and phrase is searched once.
final class _MatchCache {
  _MatchCache(this.text, this._original, this.features, this.pack);

  final String text;
  final String _original;
  final MessageFeatures features;
  final RulePack pack;
  final Map<String, bool> _lexicons = {};
  final Map<String, bool> _phrases = {};

  bool lexicon(String name) => _lexicons.putIfAbsent(name, () {
    final lex = pack.lexicons[name]!;
    for (final phrases in lex.phrases.values) {
      for (final p in phrases) {
        if (containsPhrase(text, p)) return true;
      }
    }
    return false;
  });

  bool phrase(String value) =>
      _phrases.putIfAbsent(value, () => containsPhrase(text, value));

  final Map<String, bool> _clauseResults = {};
  String? _masked;
  List<(int, int)>? _spans;

  /// Whether some clause holds a request phrase that no blocker in the SAME
  /// clause cancels (see [ClauseCondition]). Quotations are ignored.
  bool clause(ClauseCondition c) {
    final key = '${c.lexicon}|${c.blockedBy.join(',')}';
    return _clauseResults.putIfAbsent(key, () => _clauseHolds(c));
  }

  bool _clauseHolds(ClauseCondition c) {
    // The unmasked whole-text test is a cheap superset: masking only removes.
    if (!lexicon(c.lexicon)) return false;
    // The clause path reads a form that keeps line breaks, so a line can
    // end a clause; a phrase must then lie within one line.
    final masked = _masked ??= maskQuotedSpans(
      normaliseForMatching(_original, keepLineBreaks: true),
    );
    final spans = _spans ??= splitClauses(masked);
    final blocked = <int, bool>{};
    for (final phrases in pack.lexicons[c.lexicon]!.phrases.values) {
      for (final p in phrases) {
        var from = 0;
        while (true) {
          final at = indexOfPhrase(masked, p, from);
          if (at < 0) break;
          final idx = _clauseIndex(spans, at);
          if (idx < 0) {
            from = at + 1;
            continue;
          }
          final isBlocked = blocked.putIfAbsent(
            idx,
            () => _blockedIn(c, masked.substring(spans[idx].$1, spans[idx].$2)),
          );
          if (!isBlocked) return true;
          // Every other occurrence in this clause is blocked the same way.
          from = spans[idx].$2 > at ? spans[idx].$2 : at + 1;
        }
      }
    }
    return false;
  }

  bool _blockedIn(ClauseCondition c, String clauseText) {
    for (final name in c.blockedBy) {
      for (final phrases in pack.lexicons[name]!.phrases.values) {
        for (final p in phrases) {
          if (containsPhrase(clauseText, p)) return true;
        }
      }
    }
    return false;
  }

  /// The clause containing offset [at], or -1 if it falls between clauses.
  static int _clauseIndex(List<(int, int)> spans, int at) {
    var lo = 0;
    var hi = spans.length - 1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      final (s, e) = spans[mid];
      if (at < s) {
        hi = mid - 1;
      } else if (at >= e) {
        lo = mid + 1;
      } else {
        return mid;
      }
    }
    return -1;
  }
}

/// Returns the matched features if EVERY condition holds, else null.
List<MatchedFeature>? _evaluate(
  Rule rule,
  MessageFeatures f,
  _MatchCache cache,
) {
  final matched = <MatchedFeature>[];
  for (final c in rule.conditions) {
    switch (c) {
      case ArtefactCondition():
        final hit = switch (c.type) {
          ArtefactType.hostname => _hostMatches(c.value, rule.scope, f),
          ArtefactType.phone => f.phones.contains(c.value),
          ArtefactType.phrase => cache.phrase(c.value),
        };
        if (!hit) return null;
        matched.add(
          MatchedFeature(switch (c.type) {
            ArtefactType.hostname => MatchedKind.hostname,
            ArtefactType.phone => MatchedKind.phone,
            ArtefactType.phrase => MatchedKind.phrase,
          }, c.value),
        );
      case LexiconCondition():
        if (cache.lexicon(c.name) != c.expect) return null;
        // An absence is a condition, not a matched feature.
        if (c.expect) matched.add(MatchedFeature(MatchedKind.lexicon, c.name));
      case ClauseCondition():
        if (!cache.clause(c)) return null;
        matched.add(MatchedFeature(MatchedKind.lexicon, c.lexicon));
      case StructuralCondition():
        final actual = switch (c.feature) {
          StructuralFeature.hasLink => f.hasLink,
          StructuralFeature.hasPhone => f.phones.isNotEmpty,
          StructuralFeature.hasAmount => f.hasAmount,
          StructuralFeature.hasHebrew => f.languages.contains(
            DetectionLanguage.hebrew,
          ),
          StructuralFeature.hasArabic => f.languages.contains(
            DetectionLanguage.arabic,
          ),
          StructuralFeature.hasLatin => f.languages.contains(
            DetectionLanguage.english,
          ),
        };
        if (actual != c.expect) return null;
        // An absence is a condition, not a matched feature (as for a negated
        // lexicon): listed under its feature code it would read as present.
        if (c.expect) {
          matched.add(MatchedFeature(MatchedKind.structural, c.feature.code));
        }
    }
  }
  return matched;
}

/// A host matches itself (exact scope) or itself and its subdomains. A parent
/// or sibling never matches (granularity, FR-26-09).
bool _hostMatches(String ruleHost, HostScope scope, MessageFeatures f) {
  for (final h in f.hostnames) {
    if (h == ruleHost) return true;
    if (scope == HostScope.domainAndSubdomains && h.endsWith('.$ruleHost')) {
      return true;
    }
  }
  return false;
}
