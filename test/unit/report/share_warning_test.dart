// FR-16: the shareable warning is fixed sentences only.
//
// For every level that is offered, every combination of reason categories,
// in both languages: no digit, link, address, `@` or control character, the
// level attributed to the AI assessment, and none of the model's own words
// (which can quote the message) ever included.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';
import 'package:phishguard/features/report/risk_level_badge.dart';
import 'package:phishguard/features/report/share_warning.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';
import 'package:phishguard/l10n/app_localizations_he.dart';

import '../../support/harness.dart' show buildReport;

void main() {
  final locales = <String, AppLocalizations>{
    'he': AppLocalizationsHe(),
    'en': AppLocalizationsEn(),
  };
  const categories = [...kWarningAdviceOrder, 'other', 'invented_category'];

  // What a model might write: it quotes the message.
  const leaky =
      'שלם ב-https://dhl-pay.example/il או התקשר 054-1234567, '
      'israel@post.example, משה כהן';
  RiskReport report(RiskLevel level, Set<String> reasonCategories) =>
      buildReport(
        riskLevel: level,
        reasons: [
          for (final category in reasonCategories)
            RiskReason(category: category, text: leaky),
        ],
        recommendedActions: const [leaky],
        limitations: const [leaky],
      );

  test('a low level is never offered; the others are', () {
    expect(offersShareableWarning(RiskLevel.low), isFalse);
    for (final level in [RiskLevel.medium, RiskLevel.high, RiskLevel.unknown]) {
      expect(offersShareableWarning(level), isTrue);
    }
    for (final l10n in locales.values) {
      expect(buildShareableWarning(l10n, report(RiskLevel.low, {})), isNull);
    }
  });

  for (final MapEntry(key: code, value: l10n) in locales.entries) {
    group('$code:', () {
      for (final level in [
        RiskLevel.medium,
        RiskLevel.high,
        RiskLevel.unknown,
      ]) {
        test('${level.name}: every category subset is fixed, safe text', () {
          // All 2^7 subsets of the categories.
          for (var mask = 0; mask < 1 << categories.length; mask++) {
            final chosen = {
              for (var i = 0; i < categories.length; i++)
                if (mask & (1 << i) != 0) categories[i],
            };
            final text = buildShareableWarning(l10n, report(level, chosen));
            expect(text, isNotNull, reason: '$chosen');
            expect(isShareableWarning(text!), isTrue, reason: '$chosen');
            expect(text, isNot(contains('054')));
            expect(text, isNot(contains('dhl')));
            expect(text, isNot(contains('משה')));
            expect(text, startsWith(l10n.shareWarningHeading));
            expect(text, endsWith(l10n.shareWarningFooter));
            expect(text, contains(l10n.shareWarningAdviceGeneral));
          }
        });
      }

      test('the level is attributed to the AI assessment', () {
        for (final level in [RiskLevel.medium, RiskLevel.high]) {
          final text = buildShareableWarning(l10n, report(level, {}))!;
          expect(
            text,
            contains(l10n.shareWarningAssessment(riskLevelWord(l10n, level))),
          );
        }
        expect(
          buildShareableWarning(l10n, report(RiskLevel.unknown, {})),
          contains(l10n.shareWarningAssessmentUnknown),
        );
      });

      test('advice follows the fixed order, once per category', () {
        final text = buildShareableWarning(
          l10n,
          report(RiskLevel.high, {'urgency', 'credential_request'}),
        )!;
        final credentials = text.indexOf(l10n.shareWarningAdviceCredentials);
        final urgency = text.indexOf(l10n.shareWarningAdviceUrgency);
        expect(credentials, greaterThan(0));
        expect(urgency, greaterThan(credentials));
        expect(l10n.shareWarningAdviceUrgency.allMatches(text), hasLength(1));
      });

      test('the sheet strings carry no digit or link either', () {
        for (final s in [
          l10n.shareWarningAction,
          l10n.shareWarningSheetTitle,
          l10n.shareWarningSheetExplanation,
        ]) {
          expect(isShareableWarning(s), isTrue, reason: s);
        }
      });
    });
  }

  group('isShareableWarning, the last line of defence', () {
    String char(int codePoint) => String.fromCharCode(codePoint);

    test('rejects digits in any script', () {
      expect(isShareableWarning('call 5'), isFalse);
      expect(isShareableWarning('call ${char(0x0665)}'), isFalse); // Arabic 5
    });

    test('rejects links, addresses and @', () {
      for (final s in [
        'go to https://x',
        'www.post',
        'post.example',
        'bit.ly',
        'a@b',
      ]) {
        expect(isShareableWarning(s), isFalse, reason: s);
      }
    });

    test('rejects invisible and direction characters', () {
      for (final codePoint in [
        0x200B,
        0x200E,
        0x200F,
        0x202A,
        0x202E,
        0x2066,
        0x2069,
        0xFEFF,
      ]) {
        expect(
          isShareableWarning('a${char(codePoint)}b'),
          isFalse,
          reason: 'U+${codePoint.toRadixString(16)}',
        );
      }
    });

    test('accepts plain sentences with ordinary punctuation', () {
      expect(
        isShareableWarning('Take your time. Check first, then act.'),
        isTrue,
      );
    });
  });
}
