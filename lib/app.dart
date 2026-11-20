/// The root application widget and its router.
///
/// Hebrew-first (Constitution V): the locale is fixed to `he`, and the
/// `builder` forces [TextDirection.rtl] for the whole tree so a widget that
/// forgets to request direction still lays out right-to-left.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// Seed colour for the Material 3 scheme. Chosen for AA contrast on light
/// surfaces; the full palette is derived by [ColorScheme.fromSeed].
const Color _seedColor = Color(0xFF1565C0);

/// The root widget of PhishGuard AI.
class PhishGuardApp extends StatelessWidget {
  /// Creates the root app widget.
  const PhishGuardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'PhishGuard AI',
      debugShowCheckedModeBanner: false,
      locale: const Locale('he'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: _seedColor),
      ),
      routerConfig: _appRouter,
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}

/// Application router.
///
/// Phase 2 foundation: a single placeholder route so `MaterialApp.router`
/// has a valid config. Phase 3 replaces this with the real Home/Input/Report
/// routes and the offline-indicator shell (tasks T049/T052/T055/T060).
final GoRouter _appRouter = GoRouter(
  routes: <RouteBase>[
    GoRoute(
      path: '/',
      builder: (context, state) => const _FoundationPlaceholder(),
    ),
  ],
);

/// Temporary placeholder shown by the foundation router. Not a user-facing
/// feature; replaced by the Home screen in Phase 3.
class _FoundationPlaceholder extends StatelessWidget {
  const _FoundationPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: Text('PhishGuard AI')),
    );
  }
}
