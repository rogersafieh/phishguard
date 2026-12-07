// Feature 009, T910: the development-only gate for FR-30 (constitution
// v2.7.0, Principle VIII).
//
// FR-30 is compiled into development builds only, and only when started with
// `--dart-define=OFFICIAL_REFERENCES_DEV=true` (or the development entry point
// `dev/references/main.dart`). `kReleaseMode` forces it off in a release
// build whatever the define says, and the compiler then drops every route,
// entry and card behind it. Until gate G-009-R is recorded, no release build
// may expose any part of FR-30.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether FR-30 is available in this build.
const bool kOfficialReferencesDev =
    !kReleaseMode && bool.fromEnvironment('OFFICIAL_REFERENCES_DEV');

/// Whether the home screen and the evidence summary show FR-30.
///
/// Defaults to [kOfficialReferencesDev]. Only tests and the development entry
/// point override it; `main()` never does.
final officialReferencesEnabledProvider = Provider<bool>(
  (ref) => kOfficialReferencesDev,
);
