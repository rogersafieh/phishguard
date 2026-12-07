// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 009, T909: the registry, its destinations and the application's
// verifier (FR-30-11, -12, -15; research R4, R7).

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/references/reference.dart';
import 'package:phishguard/domain/references/registry.dart';
import 'package:phishguard/domain/references/verification.dart';

void main() {
  test('one profile per organisation, every kind covered', () {
    expect(referenceRegistry.map((p) => p.id).toSet(), OrganisationId.values.toSet());
    expect(referenceRegistry.expand((p) => p.kinds).toSet(), ReferenceKind.values.toSet());
    for (final id in OrganisationId.values) {
      expect(profileFor(id).id, id);
    }
  });

  group('official destinations', () {
    for (final p in referenceRegistry) {
      final d = p.destination;
      test('${p.id.name}: https, no query or fragment, on its domain', () {
        final uri = Uri.parse(d.url);
        expect(uri.scheme, 'https');
        expect(uri.hasQuery, isFalse);
        expect(uri.hasFragment, isFalse);
        expect(uri.userInfo, isEmpty);
        expect(d.host == d.domain || d.host.endsWith('.${d.domain}'), isTrue);
      });

      test('${p.id.name}: identified from sources, with a re-check date not passed', () {
        final id = d.identification;
        expect(id.sources, isNotEmpty);
        expect(id.method, contains('not from a message'));
        expect(
          DateTime.now().toUtc().isBefore(id.reverifyBy),
          isTrue,
          reason: 're-check ${d.url} by hand and move reverifyBy (G-009-R item 1)',
        );
        expect(id.reverifyBy.isAfter(id.identifiedOn), isTrue);
      });
    }

    test('the ids are distinct', () {
      final ids = referenceRegistry.map((p) => p.destination.id).toList();
      expect(ids.toSet().length, ids.length);
    });

    test('the same-domain comparison is exact on labels', () {
      final post = israelPostProfile.destination;
      expect(post.sameDomainAs('www.israelpost.co.il'), isTrue);
      expect(post.sameDomainAs('israelpost.co.il'), isTrue);
      expect(post.sameDomainAs('ISRAELPOST.CO.IL'), isTrue);
      expect(post.sameDomainAs('israelpost.co.il.parcel-il.example'), isFalse);
      expect(post.sameDomainAs('fake-israelpost.co.il'), isFalse);
      expect(post.sameDomainAs('parcel-il.example'), isFalse);
      final police = israelPoliceProfile.destination;
      expect(police.sameDomainAs('www.gov.il'), isTrue);
      expect(police.sameDomainAs('gov.il.pay-fine.example'), isFalse);
    });
  });

  group('the application verifier', () {
    const candidate = ReferenceCandidate(
      organisation: OrganisationId.israelPost,
      kind: ReferenceKind.postalItem,
      value: 'RR123456785ZZ',
      raw: 'RR123456785ZZ',
      start: 0,
      end: 13,
      cue: ExtractionCue.s10Shape,
    );

    test('offers no check, is not synthetic, and reports no authorised integration', () async {
      const v = NoIntegrationVerifier();
      expect(v.offersCheck, isFalse);
      expect(v.isSynthetic, isFalse);
      final outcome = await v.verify(candidate);
      expect(outcome, isA<VerificationUnavailable>());
      expect((outcome as VerificationUnavailable).reason, UnavailableReason.noAuthorisedIntegration);
    });
  });
}
