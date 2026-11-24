// T429: every evidence code has Hebrew words, and an unknown one still does
// (FR-24, Constitution V).
//
// The server sends only a `code`. These strings therefore ARE the user-facing
// explanation — if one is missing, the user sees nothing about a finding that
// fired. This file is the gate that stops a new server-side code shipping
// without Hebrew copy.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/urlcheck/url_check_result.dart';
import 'package:phishguard/features/linkcheck/evidence_strings.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';

import '../support/harness.dart';

UrlFindingItem findingFor(
  UrlEvidenceCode code, {
  String rawCode = 'raw_code',
}) {
  return UrlFindingItem(
    kind: UrlEvidenceKind.observation,
    code: code,
    source: 'structural_rules',
    sourceVersion: 'structural-rules-1',
    rawCode: rawCode,
  );
}

void main() {
  group('every code resolves to Hebrew copy', () {
    test('no code produces an empty or missing string', () {
      for (final code in UrlEvidenceCode.values) {
        final text = evidenceText(he, findingFor(code));
        expect(
          text.trim(),
          isNotEmpty,
          reason: '$code has no Hebrew string — add one to app_he.arb',
        );
      }
    });

    test('every code produces DISTINCT copy', () {
      // Guards against the lazy failure mode: wiring a new code to an
      // existing string, so it renders something plausible but wrong.
      final seen = <String, UrlEvidenceCode>{};
      for (final code in UrlEvidenceCode.values) {
        if (code == UrlEvidenceCode.unrecognised) {
          continue;
        }
        final text = evidenceText(he, findingFor(code));
        expect(
          seen.containsKey(text),
          isFalse,
          reason: '$code reuses the string of ${seen[text]}',
        );
        seen[text] = code;
      }
    });

    test('the copy is Hebrew, not English', () {
      // A missing translation would silently fall back; this catches it.
      final hebrew = RegExp('[א-ת]');
      for (final code in UrlEvidenceCode.values) {
        expect(
          hebrew.hasMatch(evidenceText(he, findingFor(code))),
          isTrue,
          reason: '$code renders no Hebrew characters',
        );
      }
    });

    test('English copy exists for every code too', () {
      // English is the secondary locale (Constitution V). A code with Hebrew
      // but no English would crash the English build.
      final en = AppLocalizationsEn();
      for (final code in UrlEvidenceCode.values) {
        expect(
          evidenceText(en, findingFor(code)).trim(),
          isNotEmpty,
          reason: '$code has no English string',
        );
      }
    });
  });

  group('an unknown code degrades safely', () {
    test('names the raw code and tells the user to update', () {
      final text = evidenceText(
        he,
        findingFor(UrlEvidenceCode.unrecognised, rawCode: 'future_code_m2b'),
      );
      expect(text, contains('future_code_m2b'));
      expect(text.trim(), isNotEmpty);
      // Hebrew, not the English code description.
      expect(RegExp('[א-ת]').hasMatch(text), isTrue);
    });

    test('never throws, whatever the raw code looks like', () {
      for (final raw in <String>[
        '',
        'x',
        'a_very_long_future_code_name_that_nobody_planned_for',
        '<script>alert(1)</script>',
        'קוד',
      ]) {
        expect(
          () => evidenceText(
            he,
            findingFor(UrlEvidenceCode.unrecognised, rawCode: raw),
          ),
          returnsNormally,
        );
      }
    });
  });

  group('the copy honours the no-false-certainty rule', () {
    test('no string claims a link is safe', () {
      // Constitution IV. The absence string in particular must not read as
      // reassurance — it is the one most likely to be misread.
      final forbidden = <String>['בטוח לשימוש', 'אין סיכון', 'תקין לחלוטין'];
      for (final code in UrlEvidenceCode.values) {
        final text = evidenceText(he, findingFor(code));
        for (final phrase in forbidden) {
          expect(
            text,
            isNot(contains(phrase)),
            reason: '$code claims safety with "$phrase"',
          );
        }
      }
    });

    test('the absence string explicitly denies being a safety statement', () {
      final text = evidenceText(
        he,
        findingFor(UrlEvidenceCode.noEvidenceFound),
      );
      // "This does not mean the link is safe".
      expect(text, contains('אינו אומר שהקישור בטוח'));
    });

    test('attribution copy states it is not a safety claim', () {
      final text =
          evidenceText(he, findingFor(UrlEvidenceCode.brandDomainAttribution));
      expect(text, contains('ולא קביעה שהקישור בטוח'));
    });

    test('the restricted-zone observation denies implying safety', () {
      // The owner's correction 5: restricted registration is not safety.
      final text = evidenceText(
        he,
        findingFor(UrlEvidenceCode.ilRestrictedZone),
      );
      expect(text, contains('ואינה קביעה שהאתר בטוח'));
    });

    test('indicator copy frames findings as a reason to check', () {
      // "a reason to check rather than a conclusion".
      for (final code in <UrlEvidenceCode>[
        UrlEvidenceCode.brandConfusableHost,
        UrlEvidenceCode.embeddedDomainInSubdomain,
      ]) {
        expect(
          evidenceText(he, findingFor(code)),
          contains('סיבה לבדוק ולא מסקנה'),
          reason: '$code must not read as a verdict',
        );
      }
    });
  });
}
