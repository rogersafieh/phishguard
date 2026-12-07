// Feature 009, T903: what a reference number found in a text is (FR-30-04).
//
// Pure Dart: no Flutter, no network, no storage. Nothing here is persisted,
// sent or logged (FR-30-19).

/// The organisations the registry knows. Adding one means a value here, a
/// profile in `registry.dart`, its names in both ARB files and its destination
/// on both sides of the official-site channel.
enum OrganisationId {
  /// Israel Post (the Israel Postal Company).
  israelPost,

  /// Israel Police.
  israelPolice,
}

/// What kind of reference a number is.
enum ReferenceKind {
  /// A postal item number.
  postalItem,

  /// A traffic fine (report) number.
  trafficFine,
}

/// What found a candidate.
enum ExtractionCue {
  /// The number has the UPU S10 shape; no context was needed.
  s10Shape,

  /// A tracking phrase, in a text that names Israel Post.
  postalContext,

  /// A fine or report word, in a text that names the police or traffic.
  fineContext,
}

/// The extraction method's name, recorded on every candidate.
const String kReferenceExtractionMethod = 'references.extract';

/// The extraction rules' version, recorded on every candidate.
const String kReferenceExtractorVersion = '1.0.0';

/// A reference number found in a text, on the device. Not checked with
/// anyone: found is all it is. [key] identifies the number for
/// deduplication.
final class ReferenceCandidate {
  /// Creates a candidate.
  const ReferenceCandidate({
    required this.organisation,
    required this.kind,
    required this.value,
    required this.raw,
    required this.start,
    required this.end,
    required this.cue,
    this.method = kReferenceExtractionMethod,
    this.version = kReferenceExtractorVersion,
  });

  /// The organisation such a number belongs to.
  final OrganisationId organisation;

  /// The kind of reference.
  final ReferenceKind kind;

  /// The normal form: upper case, without spaces or hyphens.
  final String value;

  /// The number as it appears in the text.
  final String raw;

  /// Where it starts in the text.
  final int start;

  /// Where it ends in the text (exclusive).
  final int end;

  /// What found it.
  final ExtractionCue cue;

  /// The extraction method.
  final String method;

  /// The extraction rules' version.
  final String version;

  /// The same number of the same kind for the same organisation.
  (OrganisationId, ReferenceKind, String) get key =>
      (organisation, kind, value);

  @override
  String toString() => 'ReferenceCandidate(${organisation.name}, ${kind.name}, '
      '${cue.name}, $start-$end)';
}
