// Feature 006: SYNTHETIC fixtures only. Nothing here is campaign intelligence,
// and nothing here is ever bundled into the app (it lives under test/).
//
// The hostnames use the reserved `.example` and `.invalid` TLDs; the numbers
// are made up; the phrases are placeholders.

import 'dart:convert';
import 'dart:typed_data';

import 'package:phishguard/data/scam_intel/pack_loader.dart';
import 'package:phishguard/domain/intel/hostname/whatwg_host_parser.dart';
import 'package:phishguard/domain/scam_intel/engine.dart';
import 'package:phishguard/domain/scam_intel/pack.dart';

/// Hebrew word "payment" (generic), written as escapes so no source file holds
/// bidirectional text.
const String heWordPayment = '\u05EA\u05E9\u05DC\u05D5\u05DD';

/// A Hebrew word used as the synthetic lexicon's second phrase.
const String heWordFee = '\u05D0\u05D2\u05E8\u05D4';

/// An Arabic word for "payment" (generic).
const String arWordPayment = '\u062F\u0641\u0639';

/// The synthetic build date.
final DateTime buildDate = DateTime.utc(2026, 6);

/// A device clock inside every default rule's review window.
DateTime inWindow() => DateTime.utc(2026, 7);

Map<String, Object?> source({String id = 'syn-src-1'}) => {
  'id': id,
  'publisher': 'Synthetic Publisher',
  'title': 'Synthetic Publication',
  'url': 'https://example.invalid/publication',
  'publishedOn': '2026-01-10',
  'retrievedOn': '2026-01-11',
  'licenceBasis': 'synthetic test fixture',
  'independenceNote': 'synthetic',
  'archiveSha256': 'a' * 64,
};

Map<String, Object?> rule(
  String id, {
  required List<Map<String, Object?>> all,
  String tier = 'A',
  String? campaign = 'synthetic-campaign',
  List<String> languages = const ['he', 'ar', 'en'],
  String? scope,
  String? distinguishing,
  String reviewedOn = '2026-05-20',
  String reviewDue = '2026-11-01',
}) => {
  'id': id,
  'tier': tier,
  'campaign': ?campaign,
  'languages': languages,
  'when': {'all': all},
  'scope': ?scope,
  'distinguishing': ?distinguishing,
  'sources': ['syn-src-1'],
  'reviewedBy': 'synthetic-reviewer',
  'reviewedOn': reviewedOn,
  'reviewDue': reviewDue,
};

Map<String, Object?> host(String v) => {
  'kind': 'artefact',
  'type': 'hostname',
  'value': v,
};
Map<String, Object?> phone(String v) => {
  'kind': 'artefact',
  'type': 'phone',
  'value': v,
};
Map<String, Object?> phrase(String v) => {
  'kind': 'artefact',
  'type': 'phrase',
  'value': v,
};
Map<String, Object?> lex(String n) => {'kind': 'lexicon', 'name': n};

/// A clause condition: [lexicon] must occur in a clause that none of
/// [blockedBy] occurs in.
Map<String, Object?> clause(
  String lexicon, [
  List<String> blockedBy = const [],
]) => {'kind': 'clause', 'lexicon': lexicon, 'blockedBy': blockedBy};

Map<String, Object?> structural(String f, {bool expect = true}) => {
  'kind': 'structural',
  'feature': f,
  'expect': expect,
};

Map<String, Object?> lexicon(String name, Map<String, List<String>> phrases) =>
    {
      'name': name,
      'sources': ['syn-src-1'],
      'phrases': phrases,
    };

/// The default synthetic pack: tier A hostname, phone and phrase rules and two
/// tier B rules (one Hebrew and English, one Arabic).
Map<String, Object?> defaultPack({
  List<Map<String, Object?>>? rules,
  List<Map<String, Object?>>? lexicons,
  String kind = 'synthetic',
  int schemaVersion = 1,
  String buildDate = '2026-06-01',
}) => {
  'schemaVersion': schemaVersion,
  'packVersion': 'synthetic-1',
  'buildDate': buildDate,
  'kind': kind,
  'sources': [source()],
  'lexicons':
      lexicons ??
      [
        lexicon('pay_demand', {
          'he': [heWordPayment, heWordFee],
          'en': ['synthetic payment demand'],
        }),
        lexicon('pay_demand_ar', {
          'ar': [arWordPayment],
        }),
      ],
  'rules':
      rules ??
      [
        rule('a-host', all: [host('host-a.synthetic.example')]),
        rule(
          'a-host-sub',
          all: [host('sub-ok.synthetic.example')],
          scope: 'domain_and_subdomains',
        ),
        rule('a-phone', all: [phone('+972501234567')]),
        rule('a-phrase', all: [phrase('zz exact phrase alpha 7731')]),
        rule(
          'b-pattern',
          tier: 'B',
          campaign: null,
          languages: ['he', 'en'],
          all: [lex('pay_demand'), structural('has_link')],
          distinguishing: 'synthetic: genuine notices carry no link',
        ),
        rule(
          'b-arabic',
          tier: 'B',
          campaign: null,
          languages: ['ar'],
          all: [lex('pay_demand_ar'), structural('has_link')],
          distinguishing: 'synthetic: genuine notices carry no link',
        ),
      ],
};

Uint8List encode(Object? pack) =>
    Uint8List.fromList(utf8.encode(jsonEncode(pack)));

/// A validated synthetic pack, or throws.
PackLoadResult loaded(Map<String, Object?> pack) {
  final result = loadRulePack(
    encode(pack),
    expectedSha256: sha256Hex(encode(pack)),
    allowSynthetic: true,
  );
  return result;
}

/// Lowercasing stand-in for the ada parser, which runs only on Android.
final class FakeHostParser implements WhatwgHostParser {
  const FakeHostParser();

  @override
  WhatwgHost? parse(String absoluteUrl) {
    final uri = Uri.tryParse(absoluteUrl);
    if (uri == null || uri.host.isEmpty) return null;
    return WhatwgHost(
      hostname: uri.host.toLowerCase(),
      type: WhatwgHostType.domain,
    );
  }
}

ScamIntelEngine engineFor(
  Map<String, Object?> pack, {
  DateTime Function()? clock,
  bool parser = true,
}) => ScamIntelEngine(
  loaded(pack),
  hostParser: parser ? const FakeHostParser() : null,
  clock: clock ?? inWindow,
);
