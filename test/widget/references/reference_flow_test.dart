// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 009, T921: the FR-30 development screens (FR-30-01 to -21; SC-01
// to SC-04, SC-07). Synthetic numbers only.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/domain/references/reference.dart';
import 'package:phishguard/domain/references/registry.dart';
import 'package:phishguard/domain/references/verification.dart';
import 'package:phishguard/features/evidence/evidence_summary_screen.dart';

import '../../../dev/references/mock_verifiers.dart';
import '../../support/harness.dart';
import 'references_support.dart';

final String s10 = bidiIsolateHost('UPU-S10');

Future<void> openDetail(WidgetTester tester, int i) async {
  await tapScrolled(tester, find.byKey(Key('reference-open-$i')));
}

void main() {
  testWidgets('absent unless FR-30 is enabled: no entry, no route, no card', (tester) async {
    final router = await startReferences(tester, enabled: false);
    expect(find.byKey(const Key('references-dev-entry')), findsNothing);
    await settle(tester, router.push('/evidence', extra: const EvidenceOpening(subject: kPostMessage)));
    expect(find.byKey(const Key('evidence-section-references')), findsNothing);
    expect(router.configuration.findMatch(Uri.parse('/references')).matches, isEmpty);
  });

  testWidgets('find: the numbers, their first three states and both rules', (tester) async {
    await startReferences(tester);
    expect(find.text(he.refDevNotice), findsOneWidget);
    await findIn(tester, '$kPostMessage\n$kFineMessage');
    await expectAccessible(tester);

    expect(find.text(he.refFoundCount(2)), findsOneWidget);
    final post = find.byKey(const Key('reference-item-0'));
    expect(find.descendant(of: post, matching: find.text(he.refItemHeading(he.refKindPostal, he.refOrgIsraelPost))), findsOneWidget);
    expect(find.descendant(of: post, matching: find.text(bidiIsolateHost('RR123456785ZZ'))), findsOneWidget);
    expect(find.descendant(of: post, matching: find.text(he.refFormatMatches(s10))), findsOneWidget);
    expect(find.descendant(of: post, matching: find.text(he.refStateNotChecked(he.refOrgIsraelPost))), findsOneWidget);

    final fine = find.byKey(const Key('reference-item-1'));
    expect(find.descendant(of: fine, matching: find.text(he.refItemHeading(he.refKindFine, he.refOrgIsraelPolice))), findsOneWidget);
    expect(find.descendant(of: fine, matching: find.text(he.refFormatNone)), findsOneWidget);
    expect(find.descendant(of: fine, matching: find.text(he.refStateNotChecked(he.refOrgIsraelPolice))), findsOneWidget);
    expect(find.byKey(const Key('reference-rules')), findsOneWidget);
  });

  testWidgets('a wrong check digit: a mismatch that does not call it fraud', (tester) async {
    await startReferences(tester);
    await findIn(tester, 'דואר ישראל: $kSyntheticPostalBadCheckDigit');
    expect(find.text(he.refFormatMismatch(s10)), findsOneWidget);
    expect(he.refFormatMismatch(s10), contains('לא מוכיח הונאה'));
  });

  testWidgets('nothing found: says nothing either way', (tester) async {
    await startReferences(tester);
    await findIn(tester, 'שלום, מה שלומך? נתראה מחר');
    expect(find.byKey(const Key('references-none')), findsOneWidget);
    expect(find.text(he.refNoneFound), findsOneWidget);
  });

  testWidgets('detail without a verifier: five states apart, no check, unavailable stated', (tester) async {
    await startReferences(tester);
    await findIn(tester, kPostMessage);
    await openDetail(tester, 0);
    await expectAccessible(tester);

    expect(stateText(tester, 'reference-state-extracted'), '${he.refStateExtracted} | ${he.refCueS10}');
    expect(stateText(tester, 'reference-state-format'), he.refFormatMatches(s10));
    expect(stateText(tester, 'reference-state-verification'), he.refStateNotChecked(he.refOrgIsraelPost));
    expect(find.byKey(const Key('reference-check')), findsNothing);
    expect(stateText(tester, 'reference-verification-unavailable'), he.refStateNoIntegration(he.refOrgIsraelPost));
    expect(find.byKey(const Key('reference-rules')), findsOneWidget);
    expect(find.byKey(const Key('reference-synthetic-banner')), findsNothing);
  });

  testWidgets("the official address is the registry's; the message's host is inert and apart", (tester) async {
    await startReferences(tester);
    await findIn(tester, kPostMessage);
    await openDetail(tester, 0);

    final official = tester.widget<Text>(find.byKey(const Key('reference-official-host')));
    expect(official.data, bidiIsolateHost('www.israelpost.co.il'));
    final hosts = tester.widget<Text>(find.byKey(const Key('reference-message-hosts')));
    expect(hosts.data, bidiIsolateHost('parcel-il.example'));
    expect(hosts.textSpan, isNull, reason: 'plain text, no spans');
    expect(find.descendant(of: find.byKey(const Key('reference-message-hosts')), matching: find.byWidgetPredicate((w) => w is RichText && (w.text as TextSpan).recognizer is TapGestureRecognizer)), findsNothing);
    expect(find.text(he.refMessageHostsDifferent), findsOneWidget);
    expect(find.text(he.refOfficialNote), findsOneWidget);
  });

  testWidgets('a message on the official domain gets the "same domain" caution, not reassurance', (tester) async {
    await startReferences(tester);
    await findIn(tester, 'דואר ישראל: RR123456785ZZ https://www.israelpost.co.il/x');
    await openDetail(tester, 0);
    expect(find.text(he.refMessageHostsSame), findsOneWidget);
    expect(he.refMessageHostsSame, contains('לא הופך את ההודעה לאמיתית'));
  });

  testWidgets('handoff: cancel opens nothing; confirm opens exactly the listed destination', (tester) async {
    final launcher = RecordingLauncher();
    await startReferences(tester, launcher: launcher);
    await findIn(tester, kFineMessage);
    await openDetail(tester, 0);

    await tapScrolled(tester, find.byKey(const Key('reference-open-official')));
    expect(find.text(he.refHandoffDialogTitle(he.refOrgIsraelPolice)), findsOneWidget);
    expect(find.text(he.refHandoffDialogBody(bidiIsolateHost('www.gov.il'))), findsOneWidget);
    await expectAccessible(tester);
    await tester.tap(find.byKey(const Key('reference-handoff-cancel')));
    await tester.pumpAndSettle();
    expect(launcher.opened, isEmpty);

    await tapScrolled(tester, find.byKey(const Key('reference-open-official')));
    await tester.tap(find.byKey(const Key('reference-handoff-confirm')));
    await tester.pumpAndSettle();
    expect(launcher.opened.single, same(israelPoliceProfile.destination));
    expect(launcher.opened.single.url, 'https://www.gov.il/he/service/police_fine_payment');
    expect(launcher.opened.single.url, isNot(contains('99900012345')));
    expect(find.byKey(const Key('reference-handoff-failed')), findsNothing);
  });

  testWidgets('handoff failure: the address to type', (tester) async {
    await startReferences(tester, launcher: RecordingLauncher(result: false));
    await findIn(tester, kPostMessage);
    await openDetail(tester, 0);
    await tapScrolled(tester, find.byKey(const Key('reference-open-official')));
    await tester.tap(find.byKey(const Key('reference-handoff-confirm')));
    await tester.pumpAndSettle();
    expect(find.text(he.refHandoffFailed(bidiIsolateHost('https://www.israelpost.co.il/'))), findsOneWidget);
  });

  testWidgets('copy: only the number, only on the tap', (tester) async {
    final copied = captureClipboard(tester);
    await startReferences(tester);
    await findIn(tester, kPostMessage);
    await openDetail(tester, 0);
    expect(copied, isEmpty);
    await tapScrolled(tester, find.byKey(const Key('reference-copy')));
    expect(copied, ['RR123456785ZZ']);
    expect(find.text(he.refCopied), findsOneWidget);
  });

  group('the synthetic verifier', () {
    Future<void> check(WidgetTester tester, String message) async {
      await startReferences(tester, verifiers: syntheticVerifiers(delay: const Duration(milliseconds: 50)));
      await findIn(tester, message);
      await openDetail(tester, 0);
      expect(find.byKey(const Key('reference-synthetic-banner')), findsOneWidget);
      expect(stateText(tester, 'reference-state-verification'), contains(he.refStateNotChecked(he.refOrgIsraelPost).substring(0, 5)));
      await tapScrolled(tester, find.byKey(const Key('reference-check')));
    }

    testWidgets('a record is labelled synthetic, never verified', (tester) async {
      await check(tester, 'דואר ישראל: $kSyntheticPostalRecord');
      final text = stateText(tester, 'reference-state-verification');
      expect(text, startsWith(he.refStateRecordSynthetic));
      expect(text, contains(he.refStatusPostalAwaitingCollection));
      expect(text, isNot(contains(he.refStateRecordVerified(he.refOrgIsraelPost))));
      expect(find.byIcon(Icons.verified_outlined), findsNothing);
      await expectAccessible(tester);
    });

    testWidgets('no record: synthetic, and not proof of fraud', (tester) async {
      await check(tester, 'דואר ישראל: $kSyntheticPostalNoRecord');
      expect(stateText(tester, 'reference-state-verification'), he.refStateNoRecordSynthetic);
    });

    testWidgets('an outage is "unavailable", never "no record"', (tester) async {
      await check(tester, 'דואר ישראל: $kSyntheticPostalOutage');
      expect(stateText(tester, 'reference-state-verification'), he.refStateServiceUnavailable);
    });

    testWidgets('fine numbers too', (tester) async {
      await startReferences(tester, verifiers: syntheticVerifiers(delay: Duration.zero));
      await findIn(tester, kFineMessage);
      await openDetail(tester, 0);
      await tapScrolled(tester, find.byKey(const Key('reference-check')));
      expect(stateText(tester, 'reference-state-verification'), contains(he.refStatusFineOutstanding));
      expect(stateText(tester, 'reference-state-verification'), startsWith(he.refStateRecordSynthetic));
    });
  });

  testWidgets('state 5 wording only for an authorised, non-synthetic record (test verifier)', (tester) async {
    await startReferences(tester, verifiers: {
      OrganisationId.israelPost: const AuthorisedTestVerifier(),
      OrganisationId.israelPolice: const NoIntegrationVerifier(),
    });
    await findIn(tester, kPostMessage);
    await openDetail(tester, 0);
    expect(find.byKey(const Key('reference-synthetic-banner')), findsNothing);
    await tapScrolled(tester, find.byKey(const Key('reference-check')));
    expect(stateText(tester, 'reference-state-verification'), startsWith(he.refStateRecordVerified(he.refOrgIsraelPost)));
    expect(he.refStateRecordVerified(he.refOrgIsraelPost), contains('לא אומר שההודעה אמיתית'));
  });

  testWidgets('a synthetic record from a non-synthetic verifier is still labelled synthetic', (tester) async {
    await startReferences(tester, verifiers: {
      OrganisationId.israelPost: const AuthorisedTestVerifier(provenance: RecordProvenance.synthetic),
      OrganisationId.israelPolice: const NoIntegrationVerifier(),
    });
    await findIn(tester, kPostMessage);
    await openDetail(tester, 0);
    await tapScrolled(tester, find.byKey(const Key('reference-check')));
    expect(stateText(tester, 'reference-state-verification'), startsWith(he.refStateRecordSynthetic));
  });

  testWidgets('the evidence summary: a separate development card; released sections unchanged', (tester) async {
    final router = await startReferences(tester);
    await settle(tester, router.push('/evidence', extra: const EvidenceOpening(subject: '$kPostMessage $kFineMessage')));
    final card = find.byKey(const Key('evidence-section-references'));
    expect(card, findsOneWidget);
    expect(find.byKey(const ValueKey('evidence-section-aiAnalysis')), findsOneWidget);
    expect(find.byKey(const ValueKey('evidence-section-linkStructure')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text(he.refFoundCount(2))), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text(he.refSectionDevLabel)), findsOneWidget);
    expect(find.descendant(of: card, matching: find.byKey(const Key('reference-rules'))), findsOneWidget);
    await expectAccessible(tester);
    // Into the detail from the summary.
    await tapScrolled(tester, find.descendant(of: card, matching: find.byKey(const Key('reference-open-1'))));
    expect(stateText(tester, 'reference-state-format'), he.refFormatNone);
  });

  testWidgets('English: left to right, English wording, a Hebrew message keeps its direction', (tester) async {
    await startReferences(tester, language: 'en');
    await tapScrolled(tester, find.byKey(const Key('references-dev-entry')));
    expect(Directionality.of(tester.element(find.text(en.refFindTitle))), TextDirection.ltr);
    await tester.enterText(find.byKey(const Key('references-input')), kPostMessage);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byKey(const Key('references-input'))).textDirection, TextDirection.rtl);
    await tapScrolled(tester, find.byKey(const Key('references-find')));
    expect(find.text(en.refFormatMatches(s10)), findsOneWidget);
    await openDetail(tester, 0);
    expect(stateText(tester, 'reference-state-verification'), en.refStateNotChecked('Israel Post'));
    expect(find.text(en.refRules), findsOneWidget);
    await expectAccessible(tester);
  });

  testWidgets('200% text: the screens lay out without overflow', (tester) async {
    await startReferences(tester, textScale: 2, verifiers: syntheticVerifiers(delay: Duration.zero));
    await findIn(tester, kPostMessage);
    expect(tester.takeException(), isNull);
    await openDetail(tester, 0);
    await tapScrolled(tester, find.byKey(const Key('reference-check')));
    await tapScrolled(tester, find.byKey(const Key('reference-open-official')));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('reference-handoff-confirm')), findsOneWidget);
  });

  testWidgets('the detail route without a number shows nothing to act on', (tester) async {
    final router = await startReferences(tester);
    await settle(tester, router.push('/references/detail'));
    expect(find.byKey(const Key('references-none')), findsOneWidget);
    expect(find.byKey(const Key('reference-open-official')), findsNothing);
  });

  test("the findings the screens show are the domain's", () {
    expect(findReferences(kPostMessage).single.candidate.value, kSyntheticPostalRecord);
    expect(findReferences(kFineMessage).single.candidate.value, kSyntheticFineRecord);
  });
}
