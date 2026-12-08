// T431: the link-check findings screen (FR-24, FR-07, NFR-13).
//
// What this screen must NOT do is most of the test surface: no risk level, no
// score, no safety wording, no clickable link, and no empty state that reads
// as "clean".

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/urlcheck/url_check_dtos.dart';
import 'package:phishguard/domain/urlcheck/url_check_service.dart';
import 'package:phishguard/features/linkcheck/link_result_screen.dart';

import '../support/harness.dart';

/// Overrides that put the screen into a given state without the transport.
List<Override> resultOverrides(UrlCheckState state) {
  return <Override>[
    ...linkCheckOverrides(),
    urlCheckServiceProvider.overrideWith(() => _StubService(state)),
  ];
}

class _StubService extends UrlCheckService {
  _StubService(this.initial);

  final UrlCheckState initial;

  @override
  UrlCheckAttempt build() =>
      UrlCheckAttempt(state: initial, requestId: 'stub-request');
}

/// The engine's real output shape for a deceptive subdomain.
UrlCheckState doneWith({
  List<Map<String, dynamic>>? urls,
  List<Map<String, dynamic>> messageFindings = const <Map<String, dynamic>>[],
}) {
  return UrlCheckDone(
    urlCheckResultFromJson(
      validCheckUrlJson(urls: urls, messageFindings: messageFindings),
    ),
  );
}

void main() {
  group('the registrable domain leads', () {
    testWidgets('shows the domain that was actually registered',
        (tester) async {
      // For bankleumi.co.il.evil.ru the answer to "whose site is this?" is
      // evil.ru — the single most useful fact the check produces (FR-07).
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(doneWith()),
      );

      expect(find.text(he.linkResultDomainHeading), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is Text && (w.data ?? '').contains('evil.ru'),
        ),
        findsWidgets,
      );
      expect(find.text(he.linkResultDomainExplanation), findsOneWidget);
    });

    testWidgets('shows the full host beneath it when they differ',
        (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(doneWith()),
      );
      expect(find.text(he.linkResultFullHostLabel), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Text &&
              (w.data ?? '').contains('bankleumi.co.il.evil.ru'),
        ),
        findsWidgets,
      );
    });

    testWidgets('says so when the domain could not be determined',
        (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(
          doneWith(
            urls: <Map<String, dynamic>>[
              <String, dynamic>{
                'index': 0,
                'host': null,
                'registrableDomain': null,
                'publicSuffix': null,
                'scheme': null,
                'hadExplicitScheme': false,
                'findings': <Map<String, dynamic>>[
                  checkFinding(kind: 'limitation', code: 'url_parse_failed'),
                ],
              },
            ],
          ),
        ),
      );
      expect(find.text(he.linkResultDomainUnknown), findsOneWidget);
      expect(find.text(he.evidenceUrlParseFailed), findsOneWidget);
    });
  });

  group('findings are grouped by what they assert', () {
    testWidgets('an indicator goes under "needs attention"', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(doneWith()),
      );
      expect(find.text(he.linkResultAttentionHeading), findsOneWidget);
      expect(find.text(he.evidenceEmbeddedDomainInSubdomain), findsOneWidget);
    });

    testWidgets('a limitation goes under "what was not checked"',
        (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(doneWith()),
      );
      expect(find.text(he.linkResultGapsHeading), findsOneWidget);
      expect(find.text(he.evidenceBrandRegistryCoverage), findsOneWidget);
    });

    testWidgets('an observation goes under "facts", not findings',
        (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(
          doneWith(
            urls: <Map<String, dynamic>>[
              <String, dynamic>{
                'index': 0,
                'host': 'bit.ly',
                'registrableDomain': 'bit.ly',
                'publicSuffix': 'ly',
                'scheme': 'https',
                'hadExplicitScheme': true,
                'findings': <Map<String, dynamic>>[
                  checkFinding(kind: 'observation', code: 'shortened_link'),
                  checkFinding(
                    kind: 'limitation',
                    code: 'destination_not_visible',
                  ),
                ],
              },
            ],
          ),
        ),
      );
      expect(find.text(he.linkResultObservationsHeading), findsOneWidget);
      expect(find.text(he.evidenceShortenedLink), findsOneWidget);
      // A shortened link is never presented as needing attention.
      expect(find.text(he.linkResultAttentionHeading), findsNothing);
      expect(find.text(he.evidenceDestinationNotVisible), findsOneWidget);
    });

    testWidgets('no attribution section while the registry is unreviewed',
        (tester) async {
      // 0 of 15 records have cleared review, so the engine emits no
      // attribution and the section must not appear (requirement 8).
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(doneWith()),
      );
      expect(find.text(he.linkResultAttributionHeading), findsNothing);
      // And the screen says why, rather than leaving it unexplained.
      expect(find.text(he.linkResultRegistryInactiveNotice), findsOneWidget);
    });

    testWidgets('an attribution renders in its own section when present',
        (tester) async {
      // Proves the section works, so approving the registry changes data and
      // not code.
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(
          doneWith(
            urls: <Map<String, dynamic>>[
              <String, dynamic>{
                'index': 0,
                'host': 'www.fibi.co.il',
                'registrableDomain': 'fibi.co.il',
                'publicSuffix': 'co.il',
                'scheme': 'https',
                'hadExplicitScheme': true,
                'findings': <Map<String, dynamic>>[
                  checkFinding(
                    kind: 'attribution',
                    code: 'brand_domain_attribution',
                    source: 'brand_registry',
                    sourceVersion: '2026-11-24-3',
                  ),
                ],
              },
            ],
          ),
        ),
      );
      expect(find.text(he.linkResultAttributionHeading), findsOneWidget);
      expect(find.text(he.evidenceBrandDomainAttribution), findsOneWidget);
    });

    testWidgets('several URLs each get a numbered card', (tester) async {
      // The server returns one entry per URL found, and a user who pasted a
      // whole SMS may well have two. Each needs its own domain section, or
      // the findings of one would read as the findings of the other.
      Map<String, dynamic> urlAt(int i, String host, String domain) {
        return <String, dynamic>{
          'index': i,
          'host': host,
          'registrableDomain': domain,
          'publicSuffix': domain.split('.').last,
          'scheme': 'https',
          'hadExplicitScheme': true,
          'findings': <Map<String, dynamic>>[
            checkFinding(kind: 'unknown', code: 'no_evidence_found'),
          ],
        };
      }

      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(
          doneWith(
            urls: <Map<String, dynamic>>[
              urlAt(0, 'evil.ru', 'evil.ru'),
              urlAt(1, 'www.example.com', 'example.com'),
            ],
          ),
        ),
      );

      // Numbered from 1, not 0 — the index is an implementation detail.
      expect(find.text(he.linkResultUrlHeading(1)), findsOneWidget);
      expect(find.text(he.linkResultUrlHeading(2)), findsOneWidget);
      expect(find.text(he.linkResultDomainHeading), findsNWidgets(2));
      expect(
        find.byWidgetPredicate(
          (w) => w is Text && (w.data ?? '').contains('example.com'),
        ),
        findsWidgets,
      );
    });

    testWidgets('a single URL gets no redundant number', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(doneWith()),
      );
      expect(find.text(he.linkResultUrlHeading(1)), findsNothing);
    });

    testWidgets('message-level findings get their own section', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(
          doneWith(
            messageFindings: <Map<String, dynamic>>[
              checkFinding(kind: 'limitation', code: 'too_many_urls'),
            ],
          ),
        ),
      );
      expect(find.text(he.linkResultMessageFindingsHeading), findsOneWidget);
      expect(find.text(he.evidenceTooManyUrls), findsOneWidget);
    });

    testWidgets('each finding shows its source and version', (tester) async {
      // Provenance is what makes a finding checkable rather than asserted.
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(doneWith()),
      );
      expect(
        find.text('${he.linkResultSourceLabel}: '
            'public_suffix_list (psl-2026-11-10)'),
        findsOneWidget,
      );
    });
  });

  group('an unknown code still produces a row', () {
    testWidgets('names the raw code instead of dropping the finding',
        (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(
          doneWith(
            urls: <Map<String, dynamic>>[
              <String, dynamic>{
                'index': 0,
                'host': 'evil.ru',
                'registrableDomain': 'evil.ru',
                'publicSuffix': 'ru',
                'scheme': 'https',
                'hadExplicitScheme': true,
                'findings': <Map<String, dynamic>>[
                  checkFinding(
                    kind: 'suspicious_indicator',
                    code: 'combosquat_token_match',
                  ),
                ],
              },
            ],
          ),
        ),
      );
      expect(
        find.text(he.linkResultUnknownFinding('combosquat_token_match')),
        findsOneWidget,
      );
      // Still placed in the right section, because the KIND decoded.
      expect(find.text(he.linkResultAttentionHeading), findsOneWidget);
    });
  });

  group('the no-usable-URL case is stated, not shown as emptiness', () {
    testWidgets('explains that nothing was checked', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(
          doneWith(urls: <Map<String, dynamic>>[]),
        ),
      );
      expect(find.text(he.linkResultNoUrlTitle), findsOneWidget);
      expect(find.text(he.linkResultNoUrlBody), findsOneWidget);
      // No domain section, because there is no domain.
      expect(find.text(he.linkResultDomainHeading), findsNothing);
    });
  });

  group('the screen makes no risk assessment', () {
    testWidgets('shows the standing not-a-verdict notice', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(doneWith()),
      );
      expect(find.text(he.linkResultNotVerdictNotice), findsOneWidget);
    });

    testWidgets('shows the notice even when nothing was found', (tester) async {
      // The case most likely to be misread as "safe".
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(
          doneWith(
            urls: <Map<String, dynamic>>[
              <String, dynamic>{
                'index': 0,
                'host': 'example.com',
                'registrableDomain': 'example.com',
                'publicSuffix': 'com',
                'scheme': 'https',
                'hadExplicitScheme': true,
                'findings': <Map<String, dynamic>>[
                  checkFinding(kind: 'unknown', code: 'no_evidence_found'),
                ],
              },
            ],
          ),
        ),
      );
      expect(find.text(he.linkResultNotVerdictNotice), findsOneWidget);
      // And the absence itself is rendered as a limitation, with its own
      // explicit denial of being a safety statement.
      expect(find.text(he.evidenceNoEvidenceFound), findsOneWidget);
      expect(find.text(he.linkResultGapsHeading), findsOneWidget);
    });

    testWidgets('renders no risk level, score or percentage', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(doneWith()),
      );
      final texts = tester
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data ?? '')
          .join(' ');
      for (final forbidden in <String>[
        '%',
        'רמת סיכון',
        'גבוה',
        'בינוני',
        'נמוך',
      ]) {
        expect(
          texts.contains(forbidden),
          isFalse,
          reason: 'the findings screen rendered "$forbidden"',
        );
      }
    });

    testWidgets('mentions safety ONLY to deny claiming it', (tester) async {
      // The word "בטוח" does appear on this screen — inside sentences that
      // say the check is NOT a safety determination. Forbidding the word
      // outright would forbid the disclaimer, so the test instead removes the
      // known denials and asserts that no affirmative mention survives.
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(doneWith()),
      );
      final mentions = tester
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data ?? '')
          .where((text) => text.contains('בטוח'))
          .toList();

      // There IS at least one — the screen must disclaim, not stay silent.
      expect(mentions, isNotEmpty);

      // And every one of them is negated: אינו / אינה / אין / לא.
      final negation = RegExp('אינו|אינה|אין |לא ');
      for (final text in mentions) {
        expect(
          negation.hasMatch(text),
          isTrue,
          reason: 'affirmative safety claim: "$text"',
        );
      }
    });

    testWidgets('offers independent verification as the next step',
        (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(doneWith()),
      );
      expect(find.text(he.linkResultWhatNextHeading), findsOneWidget);
      expect(find.text(he.linkResultWhatNextBody), findsOneWidget);
    });
  });

  group('no link is clickable (NFR-13)', () {
    testWidgets('no span carries a tap recogniser', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(doneWith()),
      );
      for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
        rich.text.visitChildren((span) {
          if (span is TextSpan) {
            expect(span.recognizer, isNull);
          }
          return true;
        });
      }
      expect(find.text(he.linkResultNotClickableNotice), findsOneWidget);
    });

    testWidgets('the domain is not inside any tappable widget', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(doneWith()),
      );
      final domain = find.byWidgetPredicate(
        (w) =>
            w is Text &&
            (w.data ?? '').contains('evil.ru') &&
            w.style?.fontFamily == 'monospace',
      );
      expect(domain, findsWidgets);
      expect(
        find.ancestor(of: domain.first, matching: find.byType(InkWell)),
        findsNothing,
      );
      expect(
        find.ancestor(of: domain.first, matching: find.byType(GestureDetector)),
        findsNothing,
      );
    });
  });

  group('a failure shows no findings', () {
    testWidgets('renders the failure reason and no evidence', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(const UrlCheckFailed(networkFailure)),
      );
      expect(find.text(he.failureTitle), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text(he.linkResultTitle),
        ),
        findsOneWidget,
      );
      expect(find.text(he.failureNetwork), findsOneWidget);
      expect(find.text(he.linkResultDomainHeading), findsNothing);
      expect(find.text(he.linkResultAttentionHeading), findsNothing);
    });

    testWidgets('says a retry needs fresh consent', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(const UrlCheckFailed(networkFailure)),
      );
      expect(find.text(he.failureRetryNeedsConsentNotice), findsOneWidget);
    });

    testWidgets('a rate limit explains the wait', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(
          const UrlCheckFailed(
            RateLimitedError(retryAfter: Duration(seconds: 90)),
          ),
        ),
      );
      expect(find.text(he.failureRateLimitedWithWait(2)), findsOneWidget);
    });
  });
}
