/// Application entry point.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/data/intel/ada_licence.dart';

void main() {
  // The vendored native ada library ships in every APK; its notice must too.
  registerAdaLicence();
  runApp(const ProviderScope(child: PhishGuardApp()));
}
