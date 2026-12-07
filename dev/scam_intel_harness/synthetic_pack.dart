// Feature 006, T672: the development harness's SYNTHETIC rule pack and sample
// messages. Nothing here is campaign intelligence: hosts use the reserved
// `.example` and `.invalid` names, the publisher is fictitious, the phrases are
// placeholders, and the pack declares `kind: synthetic`, which the production
// loader refuses. This file lives outside `lib/`, so the app never contains it.

// The escaped Hebrew and Arabic make long lines unavoidable.
// ignore_for_file: lines_longer_than_80_chars

import 'dart:convert';
import 'dart:typed_data';

import 'package:phishguard/data/intel/ada_host_parser.dart';
import 'package:phishguard/data/scam_intel/pack_loader.dart';
import 'package:phishguard/domain/intel/hostname/whatwg_host_parser.dart';
import 'package:phishguard/domain/scam_intel/engine.dart';
import 'package:phishguard/domain/scam_intel/normalise.dart';

/// The pack's build date. Rules are reviewed on it and due 179 days later, so
/// with the real device clock the harness works until [harnessReviewDue] and
/// then, correctly, reports every rule expired.
const String harnessBuildDate = '2026-11-01';

/// The review-due date of every harness rule.
const String harnessReviewDue = '2027-04-29';

Map<String, Object?> _rule(
  String id, {
  required List<Map<String, Object?>> all,
  String tier = 'B',
  String? campaign,
  List<String> languages = const ['he', 'ar', 'en'],
  String? distinguishing,
}) => {
  'id': id,
  'tier': tier,
  'campaign': ?campaign,
  'languages': languages,
  'when': {'all': all},
  'distinguishing': ?distinguishing,
  'sources': ['harness-src-1'],
  'reviewedBy': 'synthetic-reviewer',
  'reviewedOn': harnessBuildDate,
  'reviewDue': harnessReviewDue,
};

Map<String, Object?> _lex(String name) => {'kind': 'lexicon', 'name': name};

/// The harness pack, as decoded JSON.
Map<String, Object?> harnessPack() => {
  'schemaVersion': 1,
  'packVersion': 'synthetic-harness-1',
  'buildDate': harnessBuildDate,
  'kind': 'synthetic',
  'sources': [
    {
      'id': 'harness-src-1',
      'publisher': 'Synthetic Publisher',
      'title': 'Synthetic Publication (development harness)',
      'url': 'https://example.invalid/synthetic-publication',
      'publishedOn': '2026-10-01',
      'retrievedOn': '2026-10-02',
      'licenceBasis': 'synthetic development fixture',
      'independenceNote': 'synthetic',
      'archiveSha256': 'b' * 64,
    },
  ],
  'lexicons': [
    {
      'name': 'syn_pay_demand',
      'sources': ['harness-src-1'],
      'phrases': {
        'he': ['\u05EA\u05E9\u05DC\u05D5\u05DD', '\u05D0\u05D2\u05E8\u05D4'],
        'en': ['synthetic payment demand'],
      },
    },
    {
      'name': 'syn_pay_demand_ar',
      'sources': ['harness-src-1'],
      'phrases': {
        'ar': ['\u062F\u0641\u0639'],
      },
    },
    {
      'name': 'syn_voice',
      'sources': ['harness-src-1'],
      'phrases': {
        'he': ['\u05D4\u05D1\u05E0\u05E7 \u05D4\u05E1\u05D9\u05E0\u05EA\u05D8\u05D9'],
        'en': ['the synthetic bank'],
      },
    },
    {
      'name': 'syn_request',
      'sources': ['harness-src-1'],
      'phrases': {
        'he': ['\u05E9\u05DC\u05D7\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3 \u05D4\u05E1\u05D9\u05E0\u05EA\u05D8\u05D9'],
        'en': ['send the synthetic code'],
      },
    },
    {
      'name': 'syn_never',
      'sources': ['harness-src-1'],
      'phrases': {
        'he': ['\u05DC\u05E2\u05D5\u05DC\u05DD \u05DC\u05D0 \u05E0\u05D1\u05E7\u05E9'],
        'en': ['we will never ask'],
      },
    },
  ],
  'rules': [
    _rule(
      'syn-a-host',
      tier: 'A',
      campaign: 'synthetic-parcel-campaign',
      all: [
        {
          'kind': 'artefact',
          'type': 'hostname',
          'value': 'parcel-a.synthetic.example',
        },
      ],
    ),
    _rule(
      'syn-b-pay-link',
      languages: ['he', 'en'],
      all: [
        _lex('syn_pay_demand'),
        {'kind': 'structural', 'feature': 'has_link', 'expect': true},
      ],
      distinguishing: 'synthetic: the synthetic notices carry no link',
    ),
    _rule(
      'syn-b-pay-link-ar',
      languages: ['ar'],
      all: [
        _lex('syn_pay_demand_ar'),
        {'kind': 'structural', 'feature': 'has_link', 'expect': true},
      ],
      distinguishing: 'synthetic: the synthetic notices carry no link',
    ),
    _rule(
      'syn-b-code-request',
      languages: ['he', 'en'],
      all: [
        _lex('syn_voice'),
        {
          'kind': 'clause',
          'lexicon': 'syn_request',
          'blockedBy': ['syn_never'],
        },
      ],
      distinguishing:
          'synthetic: the request and no warning share one sentence',
    ),
  ],
};

/// One synthetic sample message.
enum HarnessSample {
  /// A tier A host in a Hebrew sentence.
  tierA('\u05D4\u05D7\u05D1\u05D9\u05DC\u05D4 \u05E9\u05DC\u05DA \u05DE\u05DE\u05EA\u05D9\u05E0\u05D4: https://parcel-a.synthetic.example/track'),

  /// The Hebrew tier B pattern (payment wording and a link).
  tierBHebrew('\u05E0\u05D3\u05E8\u05E9 \u05EA\u05E9\u05DC\u05D5\u05DD \u05D0\u05D2\u05E8\u05D4: https://pay.example.invalid/a'),

  /// The Arabic tier B pattern.
  tierBArabic('\u0645\u0637\u0644\u0648\u0628 \u062F\u0641\u0639: https://pay.example.invalid/b'),

  /// A request in one sentence and a warning in another: a match.
  clauseMatch('\u05D4\u05D1\u05E0\u05E7 \u05D4\u05E1\u05D9\u05E0\u05EA\u05D8\u05D9: \u05DC\u05E2\u05D5\u05DC\u05DD \u05DC\u05D0 \u05E0\u05D1\u05E7\u05E9 \u05E1\u05D9\u05E1\u05DE\u05D4.\n\u05E9\u05DC\u05D7\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3 \u05D4\u05E1\u05D9\u05E0\u05EA\u05D8\u05D9 \u05E2\u05DB\u05E9\u05D9\u05D5'),

  /// A warning in the same sentence as the request: blocked, so no match.
  clauseBlocked('\u05D4\u05D1\u05E0\u05E7 \u05D4\u05E1\u05D9\u05E0\u05EA\u05D8\u05D9: \u05DC\u05E2\u05D5\u05DC\u05DD \u05DC\u05D0 \u05E0\u05D1\u05E7\u05E9 \u05E9\u05E9\u05DC\u05D7\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3 \u05D4\u05E1\u05D9\u05E0\u05EA\u05D8\u05D9'),

  /// No documented pattern.
  noMatch('\u05E0\u05EA\u05E8\u05D0\u05D4 \u05DE\u05D7\u05E8 \u05D1\u05E2\u05E9\u05E8 \u05D1\u05DE\u05E9\u05E8\u05D3'),

  /// Longer than the engine's input bound: the analysis is incomplete.
  tooLong('');

  HarnessSample(this._text);

  final String _text;

  /// The sample's text.
  String get text => this == HarnessSample.tooLong
      ? List.filled(maxInputCodeUnits ~/ 2 + 1, '\u05D0').join(' ')
      : _text;
}

/// The harness's options. Each is a development switch, never a product one.
final class HarnessOptions {
  /// Creates options.
  const HarnessOptions({
    this.hostParser = true,
    this.expiredClock = false,
    this.corruptPack = false,
  });

  /// Use a link host parser ([harnessHostParser]); off means none is
  /// available, as on a platform without the native library.
  final bool hostParser;

  /// Judge the rules against a date after every review-due date.
  final bool expiredClock;

  /// Load the pack with a wrong expected hash.
  final bool corruptPack;
}

/// Which link host parser the harness is using.
enum HarnessHostParser {
  /// The app's own WHATWG parser: the vendored ada library, on Android.
  native,

  /// The development stand-in, where ada is unavailable (desktop tests).
  standIn,
}

/// The app's own host parser where this platform has it (Android), otherwise
/// the development stand-in. Loaded once.
final (WhatwgHostParser, HarnessHostParser) harnessHostParser =
    _loadHostParser();

(WhatwgHostParser, HarnessHostParser) _loadHostParser() {
  final ada = AdaHostParser.tryLoad();
  if (ada == null) return (const DevHostParser(), HarnessHostParser.standIn);
  return (ada, HarnessHostParser.native);
}

/// A lowercasing stand-in for the WHATWG host parser, used only where the
/// app's native ada parser is unavailable. DEVELOPMENT ONLY.
final class DevHostParser implements WhatwgHostParser {
  /// Creates the stand-in.
  const DevHostParser();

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

/// Builds a fresh engine for one check. A fresh engine per check means the
/// in-memory clock high-water mark does not carry over between checks; the
/// harness shows behaviour per check, not across a session.
///
/// [deviceClock] stands in for the device clock (tests pass a fixed date); the
/// expired-clock option overrides it.
ScamIntelEngine harnessEngine(
  HarnessOptions options, {
  DateTime Function()? deviceClock,
}) {
  final bytes = Uint8List.fromList(utf8.encode(jsonEncode(harnessPack())));
  final expected = options.corruptPack ? '0' * 64 : sha256Hex(bytes);
  return ScamIntelEngine(
    loadRulePack(bytes, expectedSha256: expected, allowSynthetic: true),
    hostParser: options.hostParser ? harnessHostParser.$1 : null,
    clock: options.expiredClock ? () => DateTime.utc(2027, 6) : deviceClock,
  );
}
