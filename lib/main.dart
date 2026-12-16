/// Application entry point.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/data/history/file_history_repository.dart';
import 'package:phishguard/data/history/key_store.dart';
import 'package:phishguard/data/intel/ada_licence.dart';
import 'package:phishguard/data/ocr/ocr_licences.dart';
import 'package:phishguard/features/history/history_providers.dart';
import 'package:phishguard/features/history/history_settings.dart';
import 'package:phishguard/features/settings/app_language.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The vendored native ada library ships in every APK; its notice must too.
  registerAdaLicence();
  // Likewise the on-device OCR engine and its libraries (Feature 011).
  registerOcrLicences();
  // FR-29: read the interface language before the first frame, so the app
  // never starts in one language and flips to the other.
  final preferences = await SharedPreferences.getInstance();
  // Feature 012: open the encrypted on-phone history and drop reports older
  // than 30 days before the first frame (FR-013).
  final history = FileHistoryRepository(
    directory: await getApplicationSupportDirectory(),
    keyStore: SecureKeyStore(),
  );
  await history.open();
  runApp(
    ProviderScope(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          LanguagePreferenceStore(preferences),
        ),
        historyRepositoryProvider.overrideWithValue(history),
        historyPreferencesProvider.overrideWithValue(preferences),
      ],
      child: const PhishGuardApp(),
    ),
  );
}
