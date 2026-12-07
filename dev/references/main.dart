// Feature 009: the development entry point for FR-30 with synthetic
// verifiers.
//
//   flutter run -t dev/references/main.dart
//
// Starts the app as `main()` does, with the FR-30 development routes, the
// home entry, the evidence-summary card, and the SYNTHETIC verifiers of
// mock_verifiers.dart. Nothing is sent or stored. In a release build
// `kReleaseMode` removes every FR-30 route, entry and card whatever this file
// asks for, and the Android side refuses the handoff.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/data/intel/ada_licence.dart';
import 'package:phishguard/features/references/references_dev_flag.dart';
import 'package:phishguard/features/references/references_providers.dart';
import 'package:phishguard/features/settings/app_language.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mock_verifiers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerAdaLicence();
  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          LanguagePreferenceStore(preferences),
        ),
        officialReferencesEnabledProvider.overrideWithValue(true),
        referenceVerifiersProvider.overrideWithValue(syntheticVerifiers()),
      ],
      child: PhishGuardApp(router: createAppRouter(officialReferences: true)),
    ),
  );
}
