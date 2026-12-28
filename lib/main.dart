/// Application entry point.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/data/help/trusted_contact_store.dart';
import 'package:phishguard/data/intel/ada_licence.dart';
import 'package:phishguard/data/ocr/ocr_licences.dart';
import 'package:phishguard/features/display/display_settings_controller.dart';
import 'package:phishguard/features/help/help_providers.dart';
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
  runApp(
    ProviderScope(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          LanguagePreferenceStore(preferences),
        ),
        // FR-36: display mode and text size, kept on this phone only.
        displayPreferenceStoreProvider.overrideWithValue(
          DisplayPreferenceStore(preferences),
        ),
        // FR-32: the trusted contact, kept on this phone only.
        trustedContactStoreProvider.overrideWithValue(
          TrustedContactStore(preferences),
        ),
      ],
      child: const PhishGuardApp(),
    ),
  );
}
