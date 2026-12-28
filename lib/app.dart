/// The root application widget and its router.
///
/// Hebrew-first (Constitution V): Hebrew is the default interface language,
/// and the user may switch to English (FR-29, PRD Amendment 006). The
/// `builder` sets the direction of the chosen language for the whole tree
/// (right to left for Hebrew, left to right for English) so a widget that
/// forgets to request direction still lays out correctly.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/domain/display/display_settings.dart';
import 'package:phishguard/features/community/community_dev_flag.dart';
import 'package:phishguard/features/community/moderation_detail.dart';
import 'package:phishguard/features/community/moderation_screen.dart';
import 'package:phishguard/features/community/report_scam_screen.dart';
import 'package:phishguard/features/display/display_screen.dart';
import 'package:phishguard/features/display/display_settings_controller.dart';
import 'package:phishguard/features/evidence/evidence_summary_screen.dart';
import 'package:phishguard/features/evidence/link_run_consent_screen.dart';
import 'package:phishguard/features/guide/scam_guide_screen.dart';
import 'package:phishguard/features/guide/scam_type_screen.dart';
import 'package:phishguard/features/help/help_screen.dart';
import 'package:phishguard/features/home/home_screen.dart';
import 'package:phishguard/features/input/consent_step.dart';
import 'package:phishguard/features/input/input_screen.dart';
import 'package:phishguard/features/input/offline_indicator.dart';
import 'package:phishguard/features/linkcheck/link_input_screen.dart';
import 'package:phishguard/features/linkcheck/link_result_screen.dart';
import 'package:phishguard/features/phone/phone_check_screen.dart';
import 'package:phishguard/features/quiz/quiz_screen.dart';
import 'package:phishguard/features/references/find_references_screen.dart';
import 'package:phishguard/features/references/reference_detail_screen.dart';
import 'package:phishguard/features/references/reference_state_row.dart';
import 'package:phishguard/features/references/references_dev_flag.dart';
import 'package:phishguard/features/report/report_screen.dart';
import 'package:phishguard/features/report_draft/report_draft_screen.dart';
import 'package:phishguard/features/screenshot/screenshot_screen.dart';
import 'package:phishguard/features/settings/app_language.dart';
import 'package:phishguard/features/sharing/shared_text_listener.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// Seed colour for the Material 3 scheme. Chosen for AA contrast on light
/// surfaces; the full palette is derived by [ColorScheme.fromSeed].
const Color _seedColor = Color(0xFF1565C0);

/// The app's theme.
///
/// Exposed so the accessibility tests (T104–T106) measure contrast against
/// the palette the app actually ships, not a default test theme.
final ThemeData appTheme = ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: _seedColor),
);

/// The dark theme (FR-36): the same seed, the dark palette.
///
/// Exposed so the accessibility tests measure contrast against the palette
/// the app actually ships.
final ThemeData appDarkTheme = ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: _seedColor,
    brightness: Brightness.dark,
  ),
);

/// The root widget of PhishGuard AI.
class PhishGuardApp extends ConsumerWidget {
  /// Creates the root app widget.
  ///
  /// [router] defaults to the single app-wide [appRouter], which is what the
  /// running app uses. It is injectable because a `GoRouter` owns its
  /// navigation history: a test that mounts this widget twice in one isolate
  /// would otherwise inherit the previous run's stack instead of starting
  /// cold. Pass `createAppRouter()` for a fresh history.
  const PhishGuardApp({super.key, this.router});

  /// The router to drive, or `null` for the app-wide one.
  final GoRouter? router;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final effectiveRouter = router ?? appRouter;
    final language = ref.watch(appLanguageProvider);
    final display = ref.watch(displaySettingsProvider);
    return MaterialApp.router(
      title: 'PhishGuard AI',
      debugShowCheckedModeBanner: false,
      locale: language.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: appTheme,
      darkTheme: appDarkTheme,
      themeMode: switch (display.mode) {
        DisplayMode.system => ThemeMode.system,
        DisplayMode.light => ThemeMode.light,
        DisplayMode.dark => ThemeMode.dark,
      },
      routerConfig: effectiveRouter,
      // The shared-text listener is mounted here, above the routed screens, so
      // one subscription serves the whole app and an intake arriving on any
      // screen is handled the same way (FR-23.4). It is given the router
      // explicitly because `GoRouter.of` only works inside the routed subtree.
      builder: (context, child) => MediaQuery(
        // FR-36: the device's text size times the user's choice, capped at
        // the largest size the screens are tested at.
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(
            effectiveTextScale(
              MediaQuery.textScalerOf(context).scale(1),
              display.textSize,
            ),
          ),
        ),
        child: Directionality(
          textDirection: language.textDirection,
          child: SharedTextListener(
            router: effectiveRouter,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

/// Builds the router for the paste → report flow.
///
/// `/input` and `/consent` sit inside a shell (T060) that draws the offline
/// indicator ABOVE the routed screen in a [Column], never on top of it, so the
/// banner can never cover the paste field or the primary action (FR-015).
/// `/report` is outside the shell: once a request is in flight, a connectivity
/// banner would add nothing the failure state does not already explain.
///
/// A factory rather than a single global so each test gets a router with its
/// own navigation history, starting at [initialLocation].
///
/// [communityReports] adds the FR-28 development routes (`/community/...`).
/// It defaults to [kCommunityReportsDev] and is ANDed with `!kReleaseMode`,
/// so a release build never has them, whatever a caller passes (constitution
/// v2.6.0, FR-28 clause 1).
///
/// [officialReferences] adds the FR-30 development routes (`/references...`),
/// under the same rule: it defaults to [kOfficialReferencesDev] and is ANDed
/// with `!kReleaseMode` (constitution v2.7.0, Principle VIII).
GoRouter createAppRouter({
  String initialLocation = '/home',
  bool communityReports = kCommunityReportsDev,
  bool officialReferences = kOfficialReferencesDev,
}) => GoRouter(
  initialLocation: initialLocation,
  routes: <RouteBase>[
    GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
    ShellRoute(
      builder: (context, state, child) => ComposeShell(child: child),
      routes: <RouteBase>[
        GoRoute(
          path: '/input',
          builder: (context, state) => const InputScreen(),
        ),
        GoRoute(
          path: '/consent',
          builder: (context, state) => ConsentStep(
            returnToEvidence:
                state.uri.queryParameters['returnTo'] == 'evidence',
          ),
        ),
        // FR-03, FR-05 (PRD Amendment 008): check a screenshot. Reading
        // is on the device, so it works offline; the shell's banner only
        // matters for the consent step that follows.
        GoRoute(
          path: '/screenshot',
          builder: (context, state) => const ScreenshotScreen(),
        ),
      ],
    ),
    GoRoute(path: '/report', builder: (context, state) => const ReportScreen()),
    // FR-24: the AI-free link check. `/link` is inside the same shell as
    // the compose screens, because it is a screen the user can be on with
    // no connection and the offline banner belongs above it. `/link/result`
    // is outside, for the same reason `/report` is: once a request is in
    // flight a connectivity banner adds nothing the failure state does not
    // already explain.
    ShellRoute(
      builder: (context, state, child) => ComposeShell(child: child),
      routes: <RouteBase>[
        GoRoute(
          path: '/link',
          builder: (context, state) => const LinkInputScreen(),
        ),
      ],
    ),
    GoRoute(
      path: '/link/result',
      builder: (context, state) => const LinkResultScreen(),
    ),
    // FR-27: "What the checks found". Outside the compose shells, like
    // the result screens it is opened from. Its state lives in the screen
    // (research R1), so the route only carries what it is about.
    GoRoute(
      path: '/evidence',
      builder: (context, state) => EvidenceSummaryScreen(
        opening: state.extra is EvidenceOpening
            ? state.extra! as EvidenceOpening
            : null,
      ),
    ),
    GoRoute(
      path: '/evidence/link-consent',
      builder: (context, state) => LinkRunConsentScreen(
        subject: state.extra is String ? state.extra! as String : '',
      ),
    ),
    // FR-31 (PRD Amendment 009): the scam quiz. On the device only.
    GoRoute(path: '/quiz', builder: (context, state) => const QuizScreen()),
    // FR-32 (PRD Amendment 009): help and emergency contacts.
    GoRoute(path: '/help', builder: (context, state) => const HelpScreen()),
    // FR-33 (PRD Amendment 009): the scam types guide.
    GoRoute(
      path: '/guide',
      builder: (context, state) => const ScamGuideScreen(),
      routes: <RouteBase>[
        GoRoute(
          path: ':id',
          builder: (context, state) =>
              ScamTypeScreen(typeId: state.pathParameters['id'] ?? ''),
        ),
      ],
    ),
    // FR-28, development builds only (Feature 008). In memory, never sent.
    if (communityReports && !kReleaseMode) ...<RouteBase>[
      GoRoute(
        path: '/community/report',
        builder: (context, state) => const ReportScamScreen(),
      ),
      GoRoute(
        path: '/community/moderation',
        builder: (context, state) => const ModerationScreen(),
      ),
      GoRoute(
        path: '/community/moderation/report',
        builder: (context, state) => ModerationDetailScreen(
          reportId: state.extra is String ? state.extra! as String : '',
        ),
      ),
    ],
    // FR-34 (PRD Amendment 010): the phone number check. On the device only.
    GoRoute(
      path: '/phone',
      builder: (context, state) => const PhoneCheckScreen(),
    ),
    // FR-36 (PRD Amendment 010): display mode and text size.
    GoRoute(
      path: '/display',
      builder: (context, state) => const DisplaySettingsScreen(),
    ),
    // FR-35 (PRD Amendment 010): the report draft. In memory only.
    GoRoute(
      path: '/report-draft',
      builder: (context, state) => const ReportDraftScreen(),
    ),
    // FR-30, development builds only (Feature 009). On the device; sends
    // nothing.
    if (officialReferences && !kReleaseMode) ...<RouteBase>[
      GoRoute(
        path: '/references',
        builder: (context, state) => const FindReferencesScreen(),
      ),
      GoRoute(
        path: '/references/detail',
        builder: (context, state) => ReferenceDetailScreen(
          args: state.extra is ReferenceDetailArgs
              ? state.extra! as ReferenceDetailArgs
              : null,
        ),
      ),
    ],
  ],
);

/// The application's router instance.
final GoRouter appRouter = createAppRouter();

/// Stacks the offline indicator above the compose screens.
class ComposeShell extends StatelessWidget {
  /// Creates a [ComposeShell] around [child].
  const ComposeShell({required this.child, super.key});

  /// The routed compose screen.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        const OfflineIndicator(),
        Expanded(child: child),
      ],
    );
  }
}
