// Feature 009, T907: verification outcomes and verifiers (FR-30-09, -12;
// research R7).
//
// The application contains one verifier: [NoIntegrationVerifier], which
// contacts nobody and offers no check. A verifier that contacts an
// organisation needs gate G-009-V (PRD Amendment 007 §E). Development
// verifiers live in `dev/references/` and are synthetic.

import 'package:phishguard/domain/references/reference.dart';

/// Where a record came from.
enum RecordProvenance {
  /// Invented test data from a development verifier. Never a verification.
  synthetic,

  /// Returned by an authorised integration with the organisation. No such
  /// integration exists today (G-009-V).
  authorisedIntegration,
}

/// What a record says about the reference.
enum RecordStatus {
  /// A postal item in transit.
  postalInTransit,

  /// A postal item waiting to be collected.
  postalAwaitingCollection,

  /// A postal item delivered.
  postalDelivered,

  /// A fine not yet paid.
  fineOutstanding,

  /// A fine paid or closed.
  fineSettled,
}

/// A record returned for a reference.
final class ReferenceRecord {
  /// Creates a record.
  const ReferenceRecord({
    required this.organisation,
    required this.kind,
    required this.value,
    required this.status,
    required this.checkedAt,
    required this.verifierId,
    required this.provenance,
  });

  /// The organisation.
  final OrganisationId organisation;

  /// The kind of reference.
  final ReferenceKind kind;

  /// The reference, in normal form.
  final String value;

  /// What the record says.
  final RecordStatus status;

  /// When the verifier answered.
  final DateTime checkedAt;

  /// The verifier that answered.
  final String verifierId;

  /// Where the record came from.
  final RecordProvenance provenance;
}

/// Why verification is unavailable.
enum UnavailableReason {
  /// The app has no authorised connection to the organisation.
  noAuthorisedIntegration,

  /// The service did not answer.
  serviceUnavailable,
}

/// The outcome of asking a verifier about one reference.
sealed class VerificationOutcome {
  const VerificationOutcome();
}

/// Not checked with the organisation: the default for every reference.
final class NotChecked extends VerificationOutcome {
  /// Creates the outcome.
  const NotChecked();
}

/// Verification could not be done. Never the same as "no record".
final class VerificationUnavailable extends VerificationOutcome {
  /// Creates the outcome.
  const VerificationUnavailable(this.reason);

  /// Why.
  final UnavailableReason reason;
}

/// The verifier answered and has no record. Does not by itself prove fraud.
final class NoRecord extends VerificationOutcome {
  /// Creates the outcome.
  const NoRecord(this.provenance);

  /// Who answered: a synthetic verifier or an authorised integration.
  final RecordProvenance provenance;
}

/// The verifier answered with a record. Does not make a message genuine.
final class RecordFound extends VerificationOutcome {
  /// Creates the outcome.
  const RecordFound(this.record);

  /// The record.
  final ReferenceRecord record;
}

/// Answers whether an organisation has a record of a reference.
abstract interface class ReferenceVerifier {
  /// The verifier's identifier, recorded on its records.
  String get id;

  /// True for a development verifier with synthetic records.
  bool get isSynthetic;

  /// Whether the app may offer the user a check through this verifier.
  bool get offersCheck;

  /// Checks one [candidate], once, on the user's explicit action.
  Future<VerificationOutcome> verify(ReferenceCandidate candidate);
}

/// The application's verifier for every organisation: there is no authorised
/// integration, so it contacts nobody and offers no check.
final class NoIntegrationVerifier implements ReferenceVerifier {
  /// Creates the verifier.
  const NoIntegrationVerifier();

  @override
  String get id => 'none';

  @override
  bool get isSynthetic => false;

  @override
  bool get offersCheck => false;

  @override
  Future<VerificationOutcome> verify(ReferenceCandidate candidate) async =>
      const VerificationUnavailable(UnavailableReason.noAuthorisedIntegration);
}
