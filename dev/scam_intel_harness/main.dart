// Feature 006, T672: entry point of the DEVELOPMENT-ONLY scam-pattern harness.
//
//   flutter run -t dev/scam_intel_harness/main.dart
//
// This is not the app's entry point (that is lib/main.dart, which never
// imports this directory), and it is never built into a release.

import 'package:flutter/material.dart';

import 'harness_app.dart';

void main() => runApp(const ScamIntelHarnessApp());
