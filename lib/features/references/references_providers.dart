// Feature 009, T910: what the FR-30 screens read (FR-30-11, -12, -16).
//
// The application's verifier for every organisation is
// [NoIntegrationVerifier]: it contacts nobody and offers no check. Only the
// development entry point (`dev/references/main.dart`) and tests override
// [referenceVerifiersProvider], with synthetic verifiers.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/domain/references/reference.dart';
import 'package:phishguard/domain/references/registry.dart';
import 'package:phishguard/domain/references/verification.dart';
import 'package:phishguard/features/references/official_site_launcher.dart';

/// The organisation registry.
final referenceRegistryProvider = Provider<List<OrganisationProfile>>(
  (ref) => referenceRegistry,
);

/// The verifier for each organisation.
final referenceVerifiersProvider =
    Provider<Map<OrganisationId, ReferenceVerifier>>(
  (ref) => <OrganisationId, ReferenceVerifier>{
    for (final id in OrganisationId.values) id: const NoIntegrationVerifier(),
  },
);

/// The official-site launcher.
final officialSiteLauncherProvider = Provider<OfficialSiteLauncher>(
  (ref) => const PlatformOfficialSiteLauncher(),
);
