// Shared scaffolding for the Phase 3 widget and unit tests.
//
// Not a test file itself. Everything here is offline by construction: the
// fake API never touches the network, and no test needs an API key or a real
// Anthropic call.

import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Override` (the type of ProviderScope.overrides) lives in misc.dart in
// Riverpod 3.x, not in the main export surface.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/analysis/analysis_api.dart';
import 'package:phishguard/data/analysis/install_token.dart';
import 'package:phishguard/data/connectivity/connectivity_service.dart';
import 'package:phishguard/data/urlcheck/url_check_api.dart';
import 'package:phishguard/domain/analysis/pasted_message.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';
import 'package:phishguard/features/input/input_controller.dart';
import 'package:phishguard/features/report/report_controller.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_he.dart';

// Re-exported so test files can name the override list type via this harness.
export 'package:flutter_riverpod/misc.dart' show Override;

/// The Hebrew strings, for tests that assert on exact copy.
final AppLocalizations he = AppLocalizationsHe();

/// A connectivity fake whose state the test drives.
///
/// [setOnline] pushes a change through [onlineChanges] so a test can watch the
/// UI react to going offline and back, not just to a fixed initial state.
///
/// A test that constructs one of these should register [dispose] with
/// `addTearDown`, so the controller never outlives the test — an open stream
/// is exactly the kind of dangling async work that wedges a device suite.
/// Fakes created implicitly by [offlineSafeOverrides] keep a fixed state and
/// are never written to, so they need no teardown.
class FakeConnectivityService implements ConnectivityService {
  /// Creates a fake reporting [online].
  FakeConnectivityService({this.online = true});

  /// Whether the device currently appears connected.
  bool online;

  final StreamController<bool> _changes = StreamController<bool>.broadcast();

  /// Reports a connectivity change to every listener.
  void setOnline({required bool value}) {
    online = value;
    if (!_changes.isClosed) {
      _changes.add(value);
    }
  }

  /// Releases the stream controller.
  Future<void> dispose() => _changes.close();

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<bool> get onlineChanges => _changes.stream;
}

/// An [AnalysisApi] stand-in that returns canned JSON and records what it was
/// asked to send — so a test can prove both WHAT was uploaded and that
/// nothing was uploaded at all.
class FakeAnalysisApi implements AnalysisApi {
  /// Creates a fake returning [response], or throwing [error] when set.
  FakeAnalysisApi({Map<String, dynamic>? response, this.error})
      : response = response ?? validReportJson();

  /// The canned success payload.
  Map<String, dynamic> response;

  /// When set, `analyze` throws this instead of returning. Typed as
  /// [Exception] because every failure the service layer understands is an
  /// `AppError`, which implements it.
  Exception? error;

  /// When set, `analyze` parks on this before responding.
  ///
  /// Without it the fake resolves inside a single microtask, so a test can
  /// never observe the `pending` state or the progress screen — the attempt
  /// would already be terminal by the time the first frame is pumped.
  ///
  /// A parked call still honours cancellation (see [analyze]), so gating does
  /// not strand a request.
  Completer<void>? gate;

  /// Every request body this fake was given, in order. Empty means the app
  /// never attempted an upload.
  final List<Map<String, dynamic>> sentBodies = <Map<String, dynamic>>[];

  /// The `text` field of each recorded request body.
  List<String> get sentTexts =>
      sentBodies.map((body) => body['text'] as String).toList();

  @override
  Future<Map<String, dynamic>> analyze({
    required Map<String, dynamic> body,
    required String installToken,
    required String clientVersion,
    Object? cancelToken,
  }) async {
    sentBodies.add(body);

    final hold = gate;
    if (hold != null) {
      final token = cancelToken;
      if (token is CancelToken) {
        // Behave like Dio: cancelling the token ENDS the call. Without this
        // the fake stays parked after a cancel, which strands the service's
        // fire-and-forget future — on a device that blocks the next test's
        // (or tearDownAll's) `pumpAndSettle` and the suite never exits.
        await Future.any<void>(<Future<void>>[hold.future, token.whenCancel]);
        if (token.isCancelled) {
          throw const CancelledError();
        }
      } else {
        await hold.future;
      }
    }

    final failure = error;
    if (failure != null) {
      throw failure;
    }
    return response;
  }
}

// --- FR-24: the AI-free link check ------------------------------------------

/// A [UrlCheckApi] stand-in that returns canned JSON and records every body it
/// was asked to send.
///
/// `sentBodies` being empty is how a test proves **nothing was transmitted** —
/// the central consent assertion for this flow.
class FakeUrlCheckApi implements UrlCheckApi {
  /// Creates a fake returning [response], or throwing [error] when set.
  FakeUrlCheckApi({Map<String, dynamic>? response, this.error})
      : response = response ?? validCheckUrlJson();

  /// The canned success payload.
  Map<String, dynamic> response;

  /// When set, `check` throws this instead of returning.
  Exception? error;

  /// When set, `check` parks on this before responding, so a test can observe
  /// the pending state.
  Completer<void>? gate;

  /// Every request body this fake was given, in order.
  final List<Map<String, dynamic>> sentBodies = <Map<String, dynamic>>[];

  /// The `text` field of each recorded body — what was actually uploaded.
  List<String> get sentTexts =>
      sentBodies.map((body) => body['text'] as String).toList();

  @override
  Future<Map<String, dynamic>> check({
    required Map<String, dynamic> body,
    required String installToken,
    required String clientVersion,
    Object? cancelToken,
  }) async {
    sentBodies.add(body);

    final hold = gate;
    if (hold != null) {
      final token = cancelToken;
      if (token is CancelToken) {
        await Future.any<void>(<Future<void>>[hold.future, token.whenCancel]);
        if (token.isCancelled) {
          throw const CancelledError();
        }
      } else {
        await hold.future;
      }
    }

    final failure = error;
    if (failure != null) {
      throw failure;
    }
    return response;
  }
}

/// Builds one finding in the wire shape.
Map<String, dynamic> checkFinding({
  required String kind,
  required String code,
  String source = 'structural_rules',
  String sourceVersion = 'structural-rules-1',
}) {
  return <String, dynamic>{
    'kind': kind,
    'code': code,
    'source': source,
    'sourceVersion': sourceVersion,
  };
}

/// A schema-valid `/v1/check-url` response.
///
/// Defaults to the shape the shipped engine really produces for a deceptive
/// subdomain: one indicator, one registry-coverage limitation, and a
/// registrable domain that differs from the host.
Map<String, dynamic> validCheckUrlJson({
  List<Map<String, dynamic>>? urls,
  List<Map<String, dynamic>> messageFindings = const <Map<String, dynamic>>[],
  String requestId = '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f',
}) {
  return <String, dynamic>{
    'requestId': requestId,
    'urls': urls ??
        <Map<String, dynamic>>[
          <String, dynamic>{
            'index': 0,
            'host': 'bankleumi.co.il.evil.ru',
            'registrableDomain': 'evil.ru',
            'publicSuffix': 'ru',
            'scheme': 'https',
            'hadExplicitScheme': true,
            'findings': <Map<String, dynamic>>[
              checkFinding(
                kind: 'suspicious_indicator',
                code: 'embedded_domain_in_subdomain',
                source: 'public_suffix_list',
                sourceVersion: 'psl-2026-11-10',
              ),
              checkFinding(
                kind: 'limitation',
                code: 'brand_registry_coverage',
                source: 'brand_registry',
                sourceVersion: '2026-11-24-3',
              ),
            ],
          },
        ],
    'messageFindings': messageFindings,
    'engineVersion': 'url-engine-m1',
    'policyVersion': 'url-check-1',
    'checkedAt': '2026-11-24T10:30:00.000Z',
  };
}

/// Overrides that keep the link-check flow offline and deterministic.
List<Override> linkCheckOverrides({
  FakeUrlCheckApi? api,
  bool online = true,
}) {
  return <Override>[
    urlCheckApiProvider.overrideWithValue(api ?? FakeUrlCheckApi()),
    connectivityServiceProvider
        .overrideWithValue(FakeConnectivityService(online: online)),
    installTokenProvider.overrideWith((ref) async => 'a' * 40),
  ];
}

/// A schema-valid analyze response.
Map<String, dynamic> validReportJson({
  String riskLevel = 'high',
  List<Map<String, dynamic>>? reasons,
  List<String>? recommendedActions,
  List<String> limitations = const <String>[],
  List<Map<String, dynamic>> urlFindings = const <Map<String, dynamic>>[],
  String requestId = '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f',
}) {
  return <String, dynamic>{
    'requestId': requestId,
    'riskLevel': riskLevel,
    'reasons': reasons ??
        <Map<String, dynamic>>[
          <String, dynamic>{'category': 'urgency', 'text': 'דחיפות חריגה'},
        ],
    'recommendedActions': recommendedActions ?? <String>['אל תלחצו על הקישור'],
    'limitations': limitations,
    'urlFindings': urlFindings,
    'modelVersion': 'claude-haiku-5-5',
    'policyVersion': '1.0.0',
    'analyzedAt': '2026-11-20T10:30:00.000Z',
  };
}

/// Builds a domain [RiskReport] directly, for screen tests that do not need
/// to exercise the transport layer.
RiskReport buildReport({
  RiskLevel riskLevel = RiskLevel.high,
  List<RiskReason>? reasons,
  List<String>? recommendedActions,
  List<String> limitations = const <String>[],
  List<UrlFinding> urlFindings = const <UrlFinding>[],
  DateTime? analyzedAt,
}) {
  return RiskReport(
    requestId: '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f',
    riskLevel: riskLevel,
    reasons: reasons ??
        const <RiskReason>[
          RiskReason(category: 'urgency', text: 'דחיפות חריגה'),
        ],
    recommendedActions: recommendedActions ?? const <String>['אל תלחצו'],
    limitations: limitations,
    urlFindings: urlFindings,
    modelVersion: 'claude-haiku-5-5',
    policyVersion: '1.0.0',
    analyzedAt: analyzedAt ?? DateTime(2026, 11, 20, 10, 30),
  );
}

/// A long but valid body, for the length-boundary tests.
String textOfLength(int length) => 'א' * length;

/// Sanity: [kMaxPastedTextLength] is the boundary the tests exercise.
const int maxText = kMaxPastedTextLength;

/// Settles the tree, or pumps a fixed number of frames when [settle] is
/// false.
///
/// An in-flight screen holds a `CircularProgressIndicator`, whose animation
/// never ends, so `pumpAndSettle` would hang there.
Future<void> _advance(WidgetTester tester, {required bool settle}) async {
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Scrolls [finder] into view, then taps it.
///
/// The compose and report screens are taller than the 800x600 test surface,
/// so a control near the bottom is present in the tree but outside the
/// viewport; tapping it directly would miss.
Future<void> tapScrolled(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Pumps a single [screen] inside the app's localization, theme and RTL
/// context — no router, for screens tested in isolation.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  List<Override> overrides = const <Override>[],
  TextScaler textScaler = TextScaler.noScaling,
  bool settle = true,
  Locale locale = const Locale('he'),
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: appTheme,
        home: screen,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: Directionality(
            textDirection: locale.languageCode == 'en'
                ? TextDirection.ltr
                : TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    ),
  );
  await _advance(tester, settle: settle);
}

/// Pumps the whole app with its real router, starting at [initialLocation].
Future<GoRouter> pumpApp(
  WidgetTester tester, {
  List<Override> overrides = const <Override>[],
  String initialLocation = '/home',
  TextScaler textScaler = TextScaler.noScaling,
  bool settle = true,
}) async {
  final router = createAppRouter(initialLocation: initialLocation);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(
        locale: const Locale('he'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: appTheme,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    ),
  );
  await _advance(tester, settle: settle);
  return router;
}

/// An [InputController] pre-seeded with session text, so a report screen can
/// be tested in isolation while its "view the text I analysed" modal still has
/// something live to read.
class SeededInputController extends InputController {
  /// Creates a controller seeded with [seed].
  SeededInputController(this.seed);

  /// The initial session text.
  final String seed;

  @override
  PastedMessage build() => PastedMessage.empty().edit(seed);
}

/// Overrides that put the report screen into an explicit [ReportViewState].
///
/// Bypassing `AnalysisService` keeps the screen tests focused on presentation;
/// the state machine itself is covered by T066 and T113.
List<Override> reportStateOverrides(
  ReportViewState state, {
  String sessionText = 'ההודעה החשודה שנבדקה',
  bool online = true,
}) {
  return <Override>[
    reportViewStateProvider.overrideWithValue(state),
    inputControllerProvider
        .overrideWith(() => SeededInputController(sessionText)),
    ...offlineSafeOverrides(online: online),
  ];
}

/// Overrides that show [report] on the report screen.
List<Override> reportOverrides(
  RiskReport report, {
  String sessionText = 'ההודעה החשודה שנבדקה',
}) =>
    reportStateOverrides(ReportReady(report), sessionText: sessionText);

/// The overrides that keep every widget test offline and deterministic.
List<Override> offlineSafeOverrides({
  FakeAnalysisApi? api,
  bool online = true,
  FakeConnectivityService? connectivity,
}) {
  return <Override>[
    analysisApiProvider.overrideWithValue(api ?? FakeAnalysisApi()),
    connectivityServiceProvider.overrideWithValue(
      connectivity ?? FakeConnectivityService(online: online),
    ),
    // Stubbed so no test touches SharedPreferences, and so the token is a
    // fixed value the fake API can be asserted against.
    installTokenProvider.overrideWith((ref) async => 'a' * 40),
  ];
}

/// The current route path of [router].
///
/// Reads `state.uri`, not `routerDelegate.currentConfiguration.uri`: for an
/// imperative `push` inside a `ShellRoute` the latter still reports the
/// shell's base location, which would make a successful navigation look like
/// a failed one.
String currentPath(GoRouter router) => router.state.uri.path;

/// Common [AppError] instances, named for readability in tests.
const AppError networkFailure = NetworkError();

/// A schema failure, the FR-010 "invalid server response" case.
const AppError schemaFailure = SchemaInvalidError();
