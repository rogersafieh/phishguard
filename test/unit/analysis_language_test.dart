// Feature 010, T1041: the AI answers in the language the user chose for the
// app (FR-29). The request carries that language code as `localeHint`,
// whatever language the message itself is written in.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/analysis/analysis_api.dart';
import 'package:phishguard/data/analysis/install_token.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart';
import 'package:phishguard/domain/analysis/consent_decision.dart';
import 'package:phishguard/features/settings/app_language.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/harness.dart';

void main() {
  const hebrewMessage = 'דחוף! החבילה שלך ממתינה. אמת את פרטי התשלום.';
  const englishMessage = 'URGENT: your parcel is waiting. Pay the fee.';

  Future<(ProviderContainer, FakeAnalysisApi)> build({String? stored}) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      uiLanguageKey: ?stored,
    });
    final preferences = await SharedPreferences.getInstance();
    final api = FakeAnalysisApi();
    final container = ProviderContainer(
      overrides: <Override>[
        analysisApiProvider.overrideWithValue(api),
        installTokenProvider.overrideWith((ref) async => 'a' * 40),
        languagePreferenceStoreProvider
            .overrideWithValue(LanguagePreferenceStore(preferences)),
      ],
    );
    addTearDown(container.dispose);
    return (container, api);
  }

  Future<String> sentLocale(ProviderContainer container, FakeAnalysisApi api,
      String text) async {
    await container
        .read(analysisServiceProvider.notifier)
        .start(ConsentDecision.create(snapshotText: text));
    return api.sentBodies.last['localeHint'] as String;
  }

  test('English app, Hebrew message: the answer is asked for in English',
      () async {
    final (container, api) = await build(stored: 'en');
    expect(await sentLocale(container, api, hebrewMessage), 'en');
  });

  test('Hebrew app, English message: the answer is asked for in Hebrew',
      () async {
    final (container, api) = await build(stored: 'he');
    expect(await sentLocale(container, api, englishMessage), 'he');
  });

  test('nothing chosen yet: Hebrew, the default', () async {
    final (container, api) = await build();
    expect(await sentLocale(container, api, englishMessage), 'he');
  });

  test('a language switch applies to the next check', () async {
    final (container, api) = await build(stored: 'he');
    expect(await sentLocale(container, api, hebrewMessage), 'he');
    await container.read(appLanguageProvider.notifier).select(AppLanguage.en);
    container.read(analysisServiceProvider.notifier).reset();
    expect(await sentLocale(container, api, hebrewMessage), 'en');
  });

  test('only the two-letter code is sent, nothing else about the language',
      () async {
    final (container, api) = await build(stored: 'en');
    await sentLocale(container, api, hebrewMessage);
    expect(api.sentBodies.last.keys.toSet(),
        <String>{'requestId', 'text', 'clientVersion', 'localeHint'});
  });
}
