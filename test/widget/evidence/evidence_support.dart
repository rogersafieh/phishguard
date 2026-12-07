// Shared set-up for the FR-27 widget tests: the real router and services
// with the network stubbed, in Hebrew (RTL) or English (LTR).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/data/analysis/analysis_api.dart';
import 'package:phishguard/data/analysis/install_token.dart';
import 'package:phishguard/data/connectivity/connectivity_service.dart';
import 'package:phishguard/data/urlcheck/url_check_api.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart';
import 'package:phishguard/domain/analysis/consent_decision.dart';
import 'package:phishguard/domain/urlcheck/url_check_service.dart';
import 'package:phishguard/features/evidence/evidence_summary_screen.dart';
import 'package:phishguard/features/input/input_controller.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';

import '../../support/harness.dart';

/// The message used throughout: wording plus one suspicious link.
const String kMessage =
    'הבנק שלכם: החשבון ננעל. היכנסו מיד https://bankleumi.co.il.evil.ru/login '
    'והזינו את הקוד שקיבלתם';

/// The address the link run sends for [kMessage].
const String kAddress = 'https://bankleumi.co.il.evil.ru/login';

/// The localisations for a language code.
AppLocalizations l10nFor(String lang) =>
    lang == 'en' ? AppLocalizationsEn() : he;

/// A running app with its container, so tests can drive the services.
class EvidenceRig {
  EvidenceRig(this.router, this.container, this.ai, this.link, this.net);

  final GoRouter router;
  final ProviderContainer container;
  final FakeAnalysisApi ai;
  final FakeUrlCheckApi link;
  final FakeConnectivityService net;

  /// Runs the AI analysis on [text] through the real service.
  Future<String> runAi(String text) async {
    container.read(inputControllerProvider.notifier).onTextChanged(text);
    final decision = ConsentDecision.create(snapshotText: text);
    await container.read(analysisServiceProvider.notifier).start(decision);
    return decision.requestId;
  }

  /// Runs the link check on [text] through the real service.
  Future<String> runLink(String text) async {
    final decision = ConsentDecision.create(snapshotText: text);
    await container.read(urlCheckServiceProvider.notifier).start(decision);
    return decision.requestId;
  }

  /// Opens the summary directly.
  Future<void> openSummary(WidgetTester tester, EvidenceOpening opening) async {
    unawaited(router.push('/evidence', extra: opening));
    await tester.pumpAndSettle();
  }
}

/// Pumps the app at `/home` in [lang].
Future<EvidenceRig> launchEvidence(
  WidgetTester tester, {
  String lang = 'he',
  FakeAnalysisApi? ai,
  FakeUrlCheckApi? link,
  bool online = true,
  TextScaler textScaler = TextScaler.noScaling,
  Size? surface = const Size(1080, 6000),
}) async {
  if (surface != null) {
    tester.view.physicalSize = surface;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  final aiApi = ai ?? FakeAnalysisApi();
  final linkApi = link ?? FakeUrlCheckApi();
  final net = FakeConnectivityService(online: online);
  final container = ProviderContainer(
    overrides: <Override>[
      analysisApiProvider.overrideWithValue(aiApi),
      urlCheckApiProvider.overrideWithValue(linkApi),
      connectivityServiceProvider.overrideWithValue(net),
      installTokenProvider.overrideWith((ref) async => 'a' * 40),
    ],
  );
  addTearDown(container.dispose);
  final router = createAppRouter();
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        locale: Locale(lang),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: appTheme,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: Directionality(
            textDirection: lang == 'he' ? TextDirection.rtl : TextDirection.ltr,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return EvidenceRig(router, container, aiApi, linkApi, net);
}

/// A finder for [finder] inside the section of [kind].
Finder inSection(String kind, Finder finder) => find.descendant(
  of: find.byKey(ValueKey('evidence-section-$kind')),
  matching: finder,
);
