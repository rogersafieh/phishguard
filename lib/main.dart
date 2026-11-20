/// Application entry point.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/app.dart';

void main() {
  runApp(
    const ProviderScope(
      child: PhishGuardApp(),
    ),
  );
}
