// Feature 009, T918: SYNTHETIC verification for development only (FR-30-14;
// research R7).
//
// Outside lib/, so no build of the app contains it. Every number and record
// here is invented:
//  - postal numbers use the ISO 3166 user-assigned country code ZZ, which no
//    postal operator uses, so none can be a real item;
//  - fine numbers start with 99900.
// Every outcome is labelled synthetic: `isSynthetic` is true and every record
// carries `RecordProvenance.synthetic`. Nothing is sent anywhere: the answers
// come from the maps below, after a short pause.

import 'package:phishguard/domain/references/reference.dart';
import 'package:phishguard/domain/references/verification.dart';

/// A synthetic postal number with a record (check digit correct).
const String kSyntheticPostalRecord = 'RR123456785ZZ';

/// A synthetic postal number with no record (check digit correct).
const String kSyntheticPostalNoRecord = 'CP314159268ZZ';

/// A synthetic postal number whose check simulates an outage.
const String kSyntheticPostalOutage = 'EE271828189ZZ';

/// A synthetic postal number with a wrong check digit.
const String kSyntheticPostalBadCheckDigit = 'RR123456784ZZ';

/// A synthetic fine number with a record.
const String kSyntheticFineRecord = '99900012345';

/// A synthetic fine number with no record.
const String kSyntheticFineNoRecord = '99900054321';

/// A synthetic fine number whose check simulates an outage.
const String kSyntheticFineOutage = '99900099999';

/// A development verifier answering from synthetic records.
final class SyntheticReferenceVerifier implements ReferenceVerifier {
  /// Creates the verifier for [organisation].
  SyntheticReferenceVerifier({
    required this.organisation,
    required this.records,
    required this.outages,
    DateTime Function()? clock,
    this.delay = const Duration(milliseconds: 400),
  }) : _clock = clock ?? DateTime.now;

  /// The organisation it stands in for.
  final OrganisationId organisation;

  /// The synthetic records, by normal-form number.
  final Map<String, RecordStatus> records;

  /// Numbers whose check simulates an outage.
  final Set<String> outages;

  /// How long an answer takes.
  final Duration delay;

  final DateTime Function() _clock;

  @override
  String get id => 'synthetic-${organisation.name}';

  @override
  bool get isSynthetic => true;

  @override
  bool get offersCheck => true;

  @override
  Future<VerificationOutcome> verify(ReferenceCandidate candidate) async {
    await Future<void>.delayed(delay);
    if (outages.contains(candidate.value)) {
      return const VerificationUnavailable(
        UnavailableReason.serviceUnavailable,
      );
    }
    final status = records[candidate.value];
    if (status == null) {
      return const NoRecord(RecordProvenance.synthetic);
    }
    return RecordFound(
      ReferenceRecord(
        organisation: organisation,
        kind: candidate.kind,
        value: candidate.value,
        status: status,
        checkedAt: _clock(),
        verifierId: id,
        provenance: RecordProvenance.synthetic,
      ),
    );
  }
}

/// The synthetic verifiers, one per organisation.
Map<OrganisationId, ReferenceVerifier> syntheticVerifiers({
  DateTime Function()? clock,
  Duration delay = const Duration(milliseconds: 400),
}) =>
    <OrganisationId, ReferenceVerifier>{
      OrganisationId.israelPost: SyntheticReferenceVerifier(
        organisation: OrganisationId.israelPost,
        records: const {
          kSyntheticPostalRecord: RecordStatus.postalAwaitingCollection,
        },
        outages: const {kSyntheticPostalOutage},
        clock: clock,
        delay: delay,
      ),
      OrganisationId.israelPolice: SyntheticReferenceVerifier(
        organisation: OrganisationId.israelPolice,
        records: const {kSyntheticFineRecord: RecordStatus.fineOutstanding},
        outages: const {kSyntheticFineOutage},
        clock: clock,
        delay: delay,
      ),
    };
