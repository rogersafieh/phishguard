/// Feature 006 (FR-26): the rule-pack model and its validation.
///
/// Pure. The pack is data; the engine contains no knowledge about any
/// campaign, body or scam type. Validation is STRICT and fail-closed: any
/// unknown key, missing field, out-of-bound value or inconsistent date makes
/// the whole pack invalid, never "partly usable".
library;

import 'package:phishguard/domain/scam_intel/normalise.dart';
import 'package:phishguard/domain/scam_intel/types.dart';

/// The only pack schema version this engine reads.
const int supportedSchemaVersion = 1;

/// Pack bounds (plan §2). A pack beyond a bound is invalid.
const int maxPackBytes = 2 * 1024 * 1024;

/// Most rules in a pack.
const int maxRules = 500;

/// Most conditions in a rule.
const int maxConditionsPerRule = 20;

/// Longest phrase, in characters.
const int maxPhraseLength = 200;

/// Most phrases in a lexicon (summed over languages).
const int maxLexiconEntries = 2000;

/// The longest review interval a rule may carry (owner, round 13: 180 days).
const int maxReviewIntervalDays = 180;

/// Shortest exact phrase a tier A artefact may use, after normalisation.
const int minArtefactPhraseLength = 8;

/// Shortest lexicon phrase, after normalisation.
const int minLexiconPhraseLength = 3;

/// Why a pack was rejected. Carries no content.
enum PackProblem {
  /// The bytes are not a JSON object of the expected shape.
  malformed,

  /// The schema version is not supported.
  unsupportedSchema,

  /// The pack holds no rules.
  emptyPack,

  /// A size or count bound is exceeded.
  overBound,

  /// The bytes do not match the hash compiled into the app.
  hashMismatch,

  /// A required field is missing or has the wrong type.
  missingField,

  /// An unknown key is present (the schema is strict).
  unknownKey,

  /// A date is not a valid `YYYY-MM-DD` date.
  badDate,

  /// Tier C is reserved and not part of this schema.
  tierCNotSupported,

  /// The tier is not A or B.
  unknownTier,

  /// An id is invalid or used twice.
  duplicateId,

  /// A rule or lexicon cites no source.
  ruleWithoutSource,

  /// A rule or lexicon cites a source the pack lacks.
  unknownSource,

  /// A rule names a lexicon the pack lacks.
  unknownLexicon,

  /// A tier B rule lacks its distinguishing feature.
  tierBWithoutDistinguishing,

  /// A tier B rule has no sourced condition.
  tierBWithoutSourcedCondition,

  /// A tier A rule has no artefact condition.
  tierAWithoutArtefact,

  /// A tier A rule names no campaign.
  tierAWithoutCampaign,

  /// A rule uses only generic structural features.
  structuralOnlyRule,

  /// The review-due date is over 180 days after the review.
  reviewIntervalTooLong,

  /// The review-due date is not after the review date.
  reviewBeforeReviewed,

  /// The review date is after the pack build date.
  reviewedAfterBuild,

  /// A source is dated after the build or retrieved before publication.
  sourceAfterBuild,

  /// An artefact value is not in its canonical form.
  badArtefact,

  /// The hostname scope is not allowed.
  badScope,

  /// A language code is not he, ar or en.
  badLanguage,

  /// A pack kind or condition kind is not allowed.
  badKind,

  /// A synthetic pack was loaded in production mode.
  syntheticPackInProduction,
}

/// The result of loading or validating a pack.
sealed class PackLoadResult {
  const PackLoadResult();
}

/// A valid pack.
final class LoadedPack extends PackLoadResult {
  /// Wraps a validated pack.
  const LoadedPack(this.pack);

  /// The pack.
  final RulePack pack;
}

/// A rejected pack: fail closed.
final class PackLoadFailure extends PackLoadResult {
  /// Creates a failure; [detail] is a field path or rule id, never content.
  const PackLoadFailure(this.problem, [this.detail]);

  /// What was wrong.
  final PackProblem problem;

  /// Where, if known.
  final String? detail;

  @override
  String toString() => 'PackLoadFailure(${problem.name})';
}

/// A source a rule cites.
final class PackSource {
  /// Creates a source.
  const PackSource({
    required this.id,
    required this.publisher,
    required this.title,
    required this.url,
    required this.publishedOn,
    required this.retrievedOn,
    required this.licenceBasis,
    required this.independenceNote,
    required this.archiveSha256,
  });

  /// Pack-unique id.
  final String id;

  /// The publishing body.
  final String publisher;

  /// The publication's title.
  final String title;

  /// The publication's URL.
  final String url;

  /// When the source was published (UTC date).
  final DateTime publishedOn;

  /// When we retrieved it (UTC date).
  final DateTime retrievedOn;

  /// The quoted licence or reuse basis.
  final String licenceBasis;

  /// Why the source is independent of any feed under evaluation.
  final String independenceNote;

  /// SHA-256 of the retrieved copy (kept outside the repository).
  final String archiveSha256;
}

/// A sourced list of phrases, per language, matched at word boundaries.
final class Lexicon {
  /// Creates a lexicon.
  const Lexicon({
    required this.name,
    required this.sourceIds,
    required this.phrases,
  });

  /// Pack-unique name.
  final String name;

  /// The sources that state this wording.
  final List<String> sourceIds;

  /// Normalised phrases, by language code.
  final Map<String, List<String>> phrases;
}

/// The kinds of artefact a tier A rule can name.
/// What a tier A artefact condition matches.
enum ArtefactType {
  /// A hostname.
  hostname,

  /// A phone number in E.164.
  phone,

  /// An exact published phrase.
  phrase,
}

/// How a hostname artefact matches.
enum HostScope {
  /// The host itself and nothing else (default).
  exactHost('exact_host'),

  /// The host and its subdomains (only where the source says so).
  domainAndSubdomains('domain_and_subdomains');

  HostScope(this.code);

  /// The code used in packs.
  final String code;
}

/// Structural features the engine computes (never sufficient alone).
enum StructuralFeature {
  /// The message has at least one link host.
  hasLink('has_link'),

  /// The message has at least one phone number.
  hasPhone('has_phone'),

  /// The message has a currency amount.
  hasAmount('has_amount'),

  /// The message contains Hebrew.
  hasHebrew('has_hebrew'),

  /// The message contains Arabic.
  hasArabic('has_arabic'),

  /// The message contains Latin letters.
  hasLatin('has_latin');

  StructuralFeature(this.code);

  /// The code used in packs.
  final String code;
}

/// One condition of a rule.
sealed class Condition {
  const Condition();
}

/// An exact, normalised published artefact.
final class ArtefactCondition extends Condition {
  /// Creates an artefact condition.
  const ArtefactCondition(this.type, this.value);

  /// What kind.
  final ArtefactType type;

  /// Canonical value: a lowercase ASCII hostname, an E.164 number, or a
  /// normalised phrase.
  final String value;
}

/// A sourced lexicon matched in the text.
final class LexiconCondition extends Condition {
  /// Creates a lexicon condition. With [expect] false the condition holds when
  /// the lexicon does NOT occur (for example a legitimate "do not share this
  /// code" warning that must keep a code-request rule from matching).
  const LexiconCondition(this.name, {this.expect = true});

  /// The lexicon's name.
  final String name;

  /// Whether the lexicon must be present (true) or absent (false).
  final bool expect;
}

/// A sourced lexicon matched inside ONE clause, with clause-scoped blockers.
///
/// It holds when some clause of the message contains a phrase of [lexicon] and
/// that SAME clause contains no phrase of any [blockedBy] lexicon. A blocker in
/// another clause has no effect, so a warning elsewhere in the message cannot
/// veto a request, and a request that sits inside a quotation is ignored. This
/// replaces a message-wide negation for the "is this a request?" question.
final class ClauseCondition extends Condition {
  /// Creates a clause condition.
  const ClauseCondition(this.lexicon, this.blockedBy);

  /// The lexicon whose phrase must occur in a clause (the request).
  final String lexicon;

  /// Lexicons whose presence in the same clause cancels that occurrence
  /// (negations, reported speech, entering a code in an application).
  final List<String> blockedBy;
}

/// Most blocker lexicons a clause condition may name.
const int maxClauseBlockers = 8;

/// A language-neutral structural feature; never documented evidence alone.
final class StructuralCondition extends Condition {
  /// Creates a structural condition.
  const StructuralCondition(this.feature, {required this.expect});

  /// The feature.
  final StructuralFeature feature;

  /// The value the rule requires.
  final bool expect;
}

/// One rule.
final class Rule {
  /// Creates a rule.
  const Rule({
    required this.id,
    required this.tier,
    required this.campaign,
    required this.languages,
    required this.conditions,
    required this.scope,
    required this.distinguishing,
    required this.sourceIds,
    required this.reviewedBy,
    required this.reviewedOn,
    required this.reviewDue,
  });

  /// Pack-unique id.
  final String id;

  /// The tier.
  final Tier tier;

  /// The documented campaign (required for tier A).
  final String? campaign;

  /// Detection languages the rule's evidence covers.
  final Set<String> languages;

  /// All must hold.
  final List<Condition> conditions;

  /// Hostname matching scope.
  final HostScope scope;

  /// Tier B: what separates it from genuine messages.
  final String? distinguishing;

  /// The cited sources.
  final List<String> sourceIds;

  /// Who reviewed the rule.
  final String reviewedBy;

  /// When (UTC date).
  final DateTime reviewedOn;

  /// When the rule expires (UTC date, inclusive).
  final DateTime reviewDue;
}

/// A validated rule pack.
final class RulePack {
  /// Creates a pack.
  const RulePack({
    required this.packVersion,
    required this.buildDate,
    required this.synthetic,
    required this.sources,
    required this.lexicons,
    required this.rules,
  });

  /// The pack's version string.
  final String packVersion;

  /// When the pack was built (UTC date).
  final DateTime buildDate;

  /// Whether this is a synthetic (test) pack.
  final bool synthetic;

  /// Sources by id.
  final Map<String, PackSource> sources;

  /// Lexicons by name.
  final Map<String, Lexicon> lexicons;

  /// The rules.
  final List<Rule> rules;
}

final RegExp _dateRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final RegExp _hex64 = RegExp(r'^[0-9a-fA-F]{64}$');
final RegExp _hostRe = RegExp(
  r'^(?=.{3,253}$)([a-z0-9]([a-z0-9\-]{0,61}[a-z0-9])?\.)+[a-z][a-z0-9\-]{0,61}[a-z0-9]$',
);
final RegExp _e164 = RegExp(r'^\+[1-9]\d{7,14}$');
final RegExp _idRe = RegExp(r'^[a-z0-9][a-z0-9_\-]{0,63}$');

DateTime? _parseDate(Object? v) {
  if (v is! String || !_dateRe.hasMatch(v)) return null;
  final y = int.parse(v.substring(0, 4));
  final m = int.parse(v.substring(5, 7));
  final d = int.parse(v.substring(8, 10));
  final dt = DateTime.utc(y, m, d);
  if (dt.year != y || dt.month != m || dt.day != d) return null;
  return dt;
}

class _Fail implements Exception {
  _Fail(this.problem, [this.detail]);
  final PackProblem problem;
  final String? detail;
}

Never _fail(PackProblem p, [String? detail]) => throw _Fail(p, detail);

Map<String, Object?> _map(Object? v, String path) {
  if (v is! Map) _fail(PackProblem.malformed, path);
  return v.map((k, val) => MapEntry(k.toString(), val));
}

List<Object?> _list(Object? v, String path) {
  if (v is! List) _fail(PackProblem.malformed, path);
  return v;
}

String _str(Map<String, Object?> m, String key, String path, {int max = 500}) {
  final v = m[key];
  if (v is! String || v.trim().isEmpty || v.length > max) {
    _fail(PackProblem.missingField, '$path.$key');
  }
  return v;
}

void _only(Map<String, Object?> m, Set<String> allowed, String path) {
  for (final k in m.keys) {
    if (!allowed.contains(k)) _fail(PackProblem.unknownKey, '$path.$k');
  }
}

/// Validates a decoded pack. Never throws: every problem is a
/// [PackLoadFailure]. [allowSynthetic] is false in production builds.
PackLoadResult validateRulePack(
  Object? decoded, {
  bool allowSynthetic = false,
}) {
  try {
    return LoadedPack(_validate(decoded, allowSynthetic));
  } on _Fail catch (f) {
    return PackLoadFailure(f.problem, f.detail);
  } on Object {
    // Anything unexpected is a rejected pack, never a crash or a partial pack.
    return const PackLoadFailure(PackProblem.malformed);
  }
}

RulePack _validate(Object? decoded, bool allowSynthetic) {
  final root = _map(decoded, r'$');
  final schema = root['schemaVersion'];
  if (schema is! int) _fail(PackProblem.missingField, r'$.schemaVersion');
  if (schema != supportedSchemaVersion) _fail(PackProblem.unsupportedSchema);
  _only(root, {
    'schemaVersion',
    'packVersion',
    'buildDate',
    'kind',
    'sources',
    'lexicons',
    'rules',
  }, r'$');

  final kind = root['kind'];
  if (kind != 'production' && kind != 'synthetic') {
    _fail(PackProblem.badKind, r'$.kind');
  }
  final synthetic = kind == 'synthetic';
  if (synthetic && !allowSynthetic) {
    _fail(PackProblem.syntheticPackInProduction);
  }
  final packVersion = _str(root, 'packVersion', r'$', max: 64);
  final build = _parseDate(root['buildDate']);
  if (build == null) _fail(PackProblem.badDate, r'$.buildDate');

  final rawRules = _list(root['rules'], r'$.rules');
  if (rawRules.isEmpty) _fail(PackProblem.emptyPack);
  if (rawRules.length > maxRules) _fail(PackProblem.overBound, r'$.rules');

  // Sources.
  final sources = <String, PackSource>{};
  for (final (i, raw) in _list(root['sources'], r'$.sources').indexed) {
    final path = '\$.sources[$i]';
    final m = _map(raw, path);
    _only(m, {
      'id',
      'publisher',
      'title',
      'url',
      'publishedOn',
      'retrievedOn',
      'licenceBasis',
      'independenceNote',
      'archiveSha256',
    }, path);
    final id = _str(m, 'id', path, max: 64);
    if (!_idRe.hasMatch(id) || sources.containsKey(id)) {
      _fail(PackProblem.duplicateId, path);
    }
    final published = _parseDate(m['publishedOn']);
    final retrieved = _parseDate(m['retrievedOn']);
    if (published == null || retrieved == null) {
      _fail(PackProblem.badDate, path);
    }
    if (published.isAfter(build) ||
        retrieved.isAfter(build) ||
        retrieved.isBefore(published)) {
      _fail(PackProblem.sourceAfterBuild, id);
    }
    final sha = _str(m, 'archiveSha256', path, max: 64);
    if (!_hex64.hasMatch(sha)) {
      _fail(PackProblem.missingField, '$path.archiveSha256');
    }
    sources[id] = PackSource(
      id: id,
      publisher: _str(m, 'publisher', path),
      title: _str(m, 'title', path),
      url: _str(m, 'url', path, max: 1000),
      publishedOn: published,
      retrievedOn: retrieved,
      licenceBasis: _str(m, 'licenceBasis', path, max: 1000),
      independenceNote: _str(m, 'independenceNote', path, max: 1000),
      archiveSha256: sha.toLowerCase(),
    );
  }

  // Lexicons.
  final lexicons = <String, Lexicon>{};
  for (final (i, raw) in _list(root['lexicons'], r'$.lexicons').indexed) {
    final path = '\$.lexicons[$i]';
    final m = _map(raw, path);
    _only(m, {'name', 'sources', 'phrases'}, path);
    final name = _str(m, 'name', path, max: 64);
    if (!_idRe.hasMatch(name) || lexicons.containsKey(name)) {
      _fail(PackProblem.duplicateId, path);
    }
    final srcIds = _sourceIds(m['sources'], sources, path);
    final phrasesRaw = _map(m['phrases'], '$path.phrases');
    final phrases = <String, List<String>>{};
    var total = 0;
    for (final lang in phrasesRaw.keys) {
      if (!_languages.contains(lang)) _fail(PackProblem.badLanguage, path);
      final out = <String>[];
      for (final p in _list(phrasesRaw[lang], '$path.phrases.$lang')) {
        if (p is! String || p.length > maxPhraseLength) {
          _fail(PackProblem.overBound, path);
        }
        final n = normaliseForMatching(p);
        if (n.length < minLexiconPhraseLength) {
          _fail(PackProblem.badArtefact, path);
        }
        out.add(n);
        total += 1;
      }
      phrases[lang] = out;
    }
    if (total == 0 || total > maxLexiconEntries) {
      _fail(PackProblem.overBound, path);
    }
    lexicons[name] = Lexicon(name: name, sourceIds: srcIds, phrases: phrases);
  }

  // Rules.
  final rules = <Rule>[];
  final ids = <String>{};
  for (final (i, raw) in rawRules.indexed) {
    rules.add(_rule(raw, '\$.rules[$i]', sources, lexicons, build, ids));
  }
  return RulePack(
    packVersion: packVersion,
    buildDate: build,
    synthetic: synthetic,
    sources: sources,
    lexicons: lexicons,
    rules: rules,
  );
}

const Set<String> _languages = {'he', 'ar', 'en'};

List<String> _sourceIds(
  Object? raw,
  Map<String, PackSource> sources,
  String path,
) {
  final list = _list(raw, '$path.sources');
  if (list.isEmpty) _fail(PackProblem.ruleWithoutSource, path);
  final out = <String>[];
  for (final s in list) {
    if (s is! String || !sources.containsKey(s)) {
      _fail(PackProblem.unknownSource, path);
    }
    out.add(s);
  }
  return out;
}

Rule _rule(
  Object? raw,
  String path,
  Map<String, PackSource> sources,
  Map<String, Lexicon> lexicons,
  DateTime build,
  Set<String> ids,
) {
  final m = _map(raw, path);
  _only(m, {
    'id',
    'tier',
    'campaign',
    'languages',
    'when',
    'scope',
    'distinguishing',
    'sources',
    'reviewedBy',
    'reviewedOn',
    'reviewDue',
  }, path);
  final id = _str(m, 'id', path, max: 64);
  if (!_idRe.hasMatch(id) || !ids.add(id)) _fail(PackProblem.duplicateId, id);

  final tierCode = m['tier'];
  final Tier tier;
  if (tierCode == 'A') {
    tier = Tier.campaignEvidence;
  } else if (tierCode == 'B') {
    tier = Tier.documentedPattern;
  } else if (tierCode == 'C') {
    _fail(PackProblem.tierCNotSupported, id);
  } else {
    _fail(PackProblem.unknownTier, id);
  }

  final campaignRaw = m['campaign'];
  final String? campaign;
  if (campaignRaw == null) {
    campaign = null;
  } else if (campaignRaw is String &&
      campaignRaw.trim().isNotEmpty &&
      campaignRaw.length <= 120) {
    campaign = campaignRaw;
  } else {
    campaign = _fail(PackProblem.missingField, '$id.campaign');
  }
  if (tier == Tier.campaignEvidence && campaign == null) {
    _fail(PackProblem.tierAWithoutCampaign, id);
  }

  final langs = <String>{};
  for (final l in _list(m['languages'], '$id.languages')) {
    if (l is! String || !_languages.contains(l)) {
      _fail(PackProblem.badLanguage, id);
    }
    langs.add(l);
  }
  if (langs.isEmpty) _fail(PackProblem.badLanguage, id);

  final scopeRaw = m['scope'] ?? 'exact_host';
  final HostScope scope;
  if (scopeRaw == 'exact_host') {
    scope = HostScope.exactHost;
  } else if (scopeRaw == 'domain_and_subdomains') {
    scope = HostScope.domainAndSubdomains;
  } else {
    _fail(PackProblem.badScope, id);
  }

  final srcIds = _sourceIds(m['sources'], sources, id);

  final when = _map(m['when'], '$id.when');
  _only(when, {'all'}, '$id.when');
  final all = _list(when['all'], '$id.when.all');
  if (all.isEmpty || all.length > maxConditionsPerRule) {
    _fail(PackProblem.overBound, id);
  }
  final conditions = <Condition>[
    for (final c in all) _condition(c, id, lexicons),
  ];

  final hasArtefact = conditions.any((c) => c is ArtefactCondition);
  final hasSourced =
      hasArtefact ||
      conditions.any(
        (c) => (c is LexiconCondition && c.expect) || c is ClauseCondition,
      );
  if (!hasSourced) _fail(PackProblem.structuralOnlyRule, id);
  if (tier == Tier.campaignEvidence && !hasArtefact) {
    _fail(PackProblem.tierAWithoutArtefact, id);
  }
  final distinguishingRaw = m['distinguishing'];
  String? distinguishing;
  if (distinguishingRaw != null) {
    if (distinguishingRaw is! String ||
        distinguishingRaw.trim().isEmpty ||
        distinguishingRaw.length > 1000) {
      _fail(PackProblem.missingField, '$id.distinguishing');
    }
    distinguishing = distinguishingRaw;
  }
  if (tier == Tier.documentedPattern) {
    if (distinguishing == null) {
      _fail(PackProblem.tierBWithoutDistinguishing, id);
    }
    if (!hasSourced) _fail(PackProblem.tierBWithoutSourcedCondition, id);
  }

  final reviewedBy = _str(m, 'reviewedBy', path, max: 120);
  final reviewedOn = _parseDate(m['reviewedOn']);
  final reviewDue = _parseDate(m['reviewDue']);
  if (reviewedOn == null || reviewDue == null) _fail(PackProblem.badDate, id);
  if (reviewedOn.isAfter(build)) _fail(PackProblem.reviewedAfterBuild, id);
  if (!reviewDue.isAfter(reviewedOn)) {
    _fail(PackProblem.reviewBeforeReviewed, id);
  }
  if (reviewDue.difference(reviewedOn).inDays > maxReviewIntervalDays) {
    _fail(PackProblem.reviewIntervalTooLong, id);
  }

  return Rule(
    id: id,
    tier: tier,
    campaign: campaign,
    languages: langs,
    conditions: conditions,
    scope: scope,
    distinguishing: distinguishing,
    sourceIds: srcIds,
    reviewedBy: reviewedBy,
    reviewedOn: reviewedOn,
    reviewDue: reviewDue,
  );
}

Condition _condition(Object? raw, String id, Map<String, Lexicon> lexicons) {
  final m = _map(raw, '$id.when.all');
  final kind = m['kind'];
  if (kind == 'artefact') {
    _only(m, {'kind', 'type', 'value'}, id);
    final value = m['value'];
    if (value is! String || value.isEmpty || value.length > maxPhraseLength) {
      _fail(PackProblem.badArtefact, id);
    }
    switch (m['type']) {
      case 'hostname':
        if (!_hostRe.hasMatch(value)) _fail(PackProblem.badArtefact, id);
        return ArtefactCondition(ArtefactType.hostname, value);
      case 'phone':
        if (!_e164.hasMatch(value)) _fail(PackProblem.badArtefact, id);
        return ArtefactCondition(ArtefactType.phone, value);
      case 'phrase':
        final n = normaliseForMatching(value);
        if (n.length < minArtefactPhraseLength) {
          _fail(PackProblem.badArtefact, id);
        }
        return ArtefactCondition(ArtefactType.phrase, n);
    }
    _fail(PackProblem.badArtefact, id);
  }
  if (kind == 'lexicon') {
    _only(m, {'kind', 'name', 'expect'}, id);
    final name = m['name'];
    if (name is! String || !lexicons.containsKey(name)) {
      _fail(PackProblem.unknownLexicon, id);
    }
    final expect = m['expect'] ?? true;
    if (expect is! bool) {
      _fail(PackProblem.missingField, id);
    }
    return LexiconCondition(name, expect: expect);
  }
  if (kind == 'clause') {
    _only(m, {'kind', 'lexicon', 'blockedBy'}, id);
    final name = m['lexicon'];
    if (name is! String || !lexicons.containsKey(name)) {
      _fail(PackProblem.unknownLexicon, id);
    }
    final blockers = <String>[];
    for (final b in _list(m['blockedBy'] ?? const [], '$id.blockedBy')) {
      if (b is! String || !lexicons.containsKey(b)) {
        _fail(PackProblem.unknownLexicon, id);
      }
      // A lexicon cannot block itself, and a blocker is named once.
      if (b == name || blockers.contains(b)) _fail(PackProblem.badKind, id);
      blockers.add(b);
    }
    if (blockers.length > maxClauseBlockers) _fail(PackProblem.overBound, id);
    return ClauseCondition(name, List.unmodifiable(blockers));
  }
  if (kind == 'structural') {
    _only(m, {'kind', 'feature', 'expect'}, id);
    final expect = m['expect'];
    if (expect is! bool) _fail(PackProblem.missingField, id);
    for (final f in StructuralFeature.values) {
      if (f.code == m['feature']) return StructuralCondition(f, expect: expect);
    }
    _fail(PackProblem.badKind, id);
  }
  _fail(PackProblem.badKind, id);
}
