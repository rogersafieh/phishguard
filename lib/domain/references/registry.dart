// Long source descriptions read better as adjacent strings than as one line.
// ignore_for_file: no_adjacent_strings_in_list

// Feature 009, T908: the organisation registry (FR-30-11) and the one call
// the feature makes: [findReferences].
//
// Each organisation is one profile: what it covers, how its numbers are found,
// which documented format applies, and its official destination. Adding an
// organisation means one more profile (and its names and destination on the
// platform side); nothing else changes.

import 'package:phishguard/domain/references/destinations.dart';
import 'package:phishguard/domain/references/extraction.dart';
import 'package:phishguard/domain/references/formats.dart';
import 'package:phishguard/domain/references/reference.dart';

/// One organisation in the registry.
final class OrganisationProfile {
  /// Creates a profile.
  const OrganisationProfile({
    required this.id,
    required this.kinds,
    required this.extractors,
    required this.formatFor,
    required this.destination,
  });

  /// The organisation.
  final OrganisationId id;

  /// The kinds of reference it covers.
  final Set<ReferenceKind> kinds;

  /// How its numbers are found, in order of preference.
  final List<ReferenceExtractor> extractors;

  /// The format result for one of its candidates: a documented check, or
  /// [NoDocumentedFormat].
  final FormatResult Function(ReferenceCandidate candidate) formatFor;

  /// Its official destination.
  final OfficialDestination destination;
}

/// A candidate with its format result.
final class ReferenceFinding {
  /// Creates a finding.
  const ReferenceFinding(this.candidate, this.format);

  /// The number found.
  final ReferenceCandidate candidate;

  /// Its format result.
  final FormatResult format;
}

FormatResult _postalFormat(ReferenceCandidate c) => checkS10(c.value);

FormatResult _noDocumentedFormat(ReferenceCandidate c) =>
    const NoDocumentedFormat();

/// Identified 2026-12-08; neither site could be opened by the project (HTTP
/// 403 to automated reading). Research R4.
final DateTime _identifiedOn = DateTime.utc(2026, 12, 8);
final DateTime _reverifyBy = DateTime.utc(2027, 3, 8);

/// Israel Post: S10 numbers anywhere; other numbers after a tracking phrase
/// when the text names Israel Post.
final OrganisationProfile israelPostProfile = OrganisationProfile(
  id: OrganisationId.israelPost,
  kinds: const {ReferenceKind.postalItem},
  extractors: <ReferenceExtractor>[
    const S10Extractor(OrganisationId.israelPost),
    ContextExtractor(
      organisation: OrganisationId.israelPost,
      kind: ReferenceKind.postalItem,
      cue: ExtractionCue.postalContext,
      trigger: kPostalTrigger,
      value: kPostalValue,
      organisationMention: kIsraelPostMention,
      minDigits: 6,
      exclude: looksLikePhoneOrAmount,
    ),
  ],
  formatFor: _postalFormat,
  destination: OfficialDestination(
    id: 'israel-post-home',
    url: 'https://www.israelpost.co.il/',
    domain: 'israelpost.co.il',
    identification: IdentificationRecord(
      sources: const <String>[
        'Wikipedia, "Israel Postal Company", infobox website '
            'www.israelpost.co.il (search index, 2026-12-08)',
        'Pages of the same domain in the search index '
            '(services.israelpost.co.il, "AboutUs")',
        'gov.il customs service "cargo-id": the Israel Post tracking number '
            'is used to trace a parcel (search summary)',
      ],
      identifiedOn: _identifiedOn,
      openedByProject: false,
      reverifyBy: _reverifyBy,
    ),
  ),
);

/// Israel Police: fine numbers after a fine or report word, when the text
/// names the police or traffic. No documented format.
final OrganisationProfile israelPoliceProfile = OrganisationProfile(
  id: OrganisationId.israelPolice,
  kinds: const {ReferenceKind.trafficFine},
  extractors: <ReferenceExtractor>[
    ContextExtractor(
      organisation: OrganisationId.israelPolice,
      kind: ReferenceKind.trafficFine,
      cue: ExtractionCue.fineContext,
      trigger: kFineTrigger,
      value: kFineValue,
      organisationMention: kPoliceOrTrafficMention,
      exclude: looksLikePhoneOrAmount,
    ),
  ],
  formatFor: _noDocumentedFormat,
  destination: OfficialDestination(
    id: 'israel-police-fine-payment',
    url: 'https://www.gov.il/he/service/police_fine_payment',
    domain: 'gov.il',
    identification: IdentificationRecord(
      sources: const <String>[
        'gov.il search-index entry "תשלום קנסות תעבורה" at this path '
            '(2026-12-08)',
        "gov.il is the government's own portal; Israel Police notices are "
            'published there (Feature 006 source register)',
      ],
      identifiedOn: _identifiedOn,
      openedByProject: false,
      reverifyBy: _reverifyBy,
    ),
  ),
);

/// The registry, in display order.
final List<OrganisationProfile> referenceRegistry = <OrganisationProfile>[
  israelPostProfile,
  israelPoliceProfile,
];

/// The profile for [id] in [registry].
OrganisationProfile profileFor(
  OrganisationId id, {
  List<OrganisationProfile>? registry,
}) =>
    (registry ?? referenceRegistry).firstWhere((p) => p.id == id);

/// The reference numbers in [text], each with its format result, in order of
/// position. The same number found twice is listed once. Runs on the device;
/// sends and stores nothing.
List<ReferenceFinding> findReferences(
  String text, {
  List<OrganisationProfile>? registry,
}) {
  final seen = <(OrganisationId, ReferenceKind, String)>{};
  final taken = <(int, int)>[];
  final findings = <ReferenceFinding>[];
  for (final profile in registry ?? referenceRegistry) {
    for (final extractor in profile.extractors) {
      for (final c in extractor.find(text)) {
        final overlaps = taken.any((r) => c.start < r.$2 && r.$1 < c.end);
        if (overlaps || !seen.add(c.key)) {
          continue;
        }
        taken.add((c.start, c.end));
        findings.add(ReferenceFinding(c, profile.formatFor(c)));
      }
    }
  }
  findings.sort((a, b) => a.candidate.start.compareTo(b.candidate.start));
  return findings;
}
