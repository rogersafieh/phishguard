// Feature 008: the development entry point for FR-28 with synthetic data.
//
//   flutter run -t dev/community/main.dart
//
// Starts the app as `main()` does, with the FR-28 development routes and the
// development queue seeded with the SYNTHETIC reports of
// synthetic_reports.dart.
// Nothing is sent or stored: the queue lives in memory and is gone when the
// app closes. In a release build `kReleaseMode` removes every FR-28 route and
// entry whatever this file asks for.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/data/intel/ada_licence.dart';
import 'package:phishguard/features/community/community_dev_flag.dart';
import 'package:phishguard/features/community/community_providers.dart';
import 'package:phishguard/features/settings/app_language.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'synthetic_reports.dart';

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
        communityReportsEnabledProvider.overrideWithValue(true),
        devQueueFactoryProvider.overrideWithValue(seededDevQueue),
      ],
      child: PhishGuardApp(router: createAppRouter(communityReports: true)),
    ),
  );
}
