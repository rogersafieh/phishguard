// Feature 008, T821: the development-only gate for FR-28 (constitution v2.6.0,
// Principle VIII; research R7).
//
// FR-28 is compiled into development builds only, and only when started with
// `--dart-define=COMMUNITY_REPORTS_DEV=true`. `kReleaseMode` forces it off in
// a release build whatever the define says, and the compiler then drops every
// route and entry behind it. Until gate G-008-R is recorded, no release build
// may expose any part of FR-28.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether FR-28 is available in this build.
const bool kCommunityReportsDev =
    !kReleaseMode && bool.fromEnvironment('COMMUNITY_REPORTS_DEV');

/// Whether the home screen shows the FR-28 development entry.
///
/// Defaults to [kCommunityReportsDev]. Only tests override it; `main()` never
/// does.
final communityReportsEnabledProvider = Provider<bool>(
  (ref) => kCommunityReportsDev,
);
