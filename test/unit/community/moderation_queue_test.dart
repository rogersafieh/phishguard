// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 008, T819: tiers, moderation, duplicates, campaigns, abuse limits and
// the development queue (FR-28-10 to -15, SC-02, SC-04). Synthetic data only.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/community/abuse.dart';
import 'package:phishguard/domain/community/campaigns.dart';
import 'package:phishguard/domain/community/dev_queue.dart';
import 'package:phishguard/domain/community/moderation.dart';
import 'package:phishguard/domain/community/report.dart';
import 'package:phishguard/domain/community/similarity.dart';

import 'support.dart';

const parcel =
    'החבילה שלך מעוכבת במכס. לשחרור יש לשלם 12.90 ש"ח עד היום: https://parcel-il.example/pay';
const parcelVariant =
    'החבילה שלך מעוכבת במכס. לשחרור יש לשלם 7.50 ש"ח עד היום בערב: https://parcel-il.example/pay';
const fine =
    'דוח תנועה על סך 250 ש"ח טרם שולם. כדי להימנע מעיקול שלמו כאן: https://pay-fine.test/x';

final citation = SourceCitation(
  publisher: 'Synthetic publisher (test data)',
  title: 'Synthetic warning',
  publishedOn: DateTime.utc(2026, 11, 30),
  retrievedOn: DateTime.utc(2026, 12, 7),
  reference: 'https://publisher.example/warning',
  synthetic: true,
);

void main() {
  group('similarity', () {
    test('amounts and placeholders do not separate variants', () {
      final a = TextFingerprint.of(parcel);
      final b = TextFingerprint.of(parcelVariant);
      expect(a.similarity(b), greaterThanOrEqualTo(kNearDuplicateThreshold));
      expect(
        TextFingerprint.of('Hi [name removed], pay 5 ILS').exact,
        TextFingerprint.of('Hi [שם הוסר], pay 9 ILS').exact,
        reason: 'placeholder language and digits do not matter',
      );
    });

    test('different campaigns are not similar', () {
      expect(TextFingerprint.of(parcel).similarity(TextFingerprint.of(fine)), lessThan(kCampaignThreshold));
    });

    test('Hebrew points and punctuation are ignored', () {
      expect(normaliseForComparison('שָׁלוֹם, עוֹלָם!'), 'שלום עולם');
    });

    test('empty texts are not similar', () {
      expect(TextFingerprint.of('').similarity(TextFingerprint.of('abc')), 0);
    });
  });

  group('moderation and tiers', () {
    final submitted = ModerationRecord.submitted(t0, held: false);

    test('every report starts unverified; held is unverified too', () {
      expect(submitted.tier, TrustTier.unverifiedCommunityReport);
      expect(ModerationRecord.submitted(t0, held: true).status, ModerationStatus.held);
      expect(ModerationRecord.submitted(t0, held: true).tier, TrustTier.unverifiedCommunityReport);
    });

    test('a review needs a reviewer, a reason and a clean residual scan', () {
      expect(submitted.review(reviewer: '', reasons: [ReviewReason.indicatorsPresent], residualClean: true, at: t0).refusal, ModerationRefusal.noReviewer);
      expect(submitted.review(reviewer: 'A', reasons: const [], residualClean: true, at: t0).refusal, ModerationRefusal.noReasons);
      expect(submitted.review(reviewer: 'A', reasons: [ReviewReason.indicatorsPresent], residualClean: false, at: t0).refusal, ModerationRefusal.residualNotClean);
      final reviewed = submitted.review(reviewer: 'A', reasons: [ReviewReason.indicatorsPresent], residualClean: true, at: t0).record!;
      expect(reviewed.tier, TrustTier.reviewedEvidence);
      expect(reviewed.reviewedBy, 'A');
      expect(reviewed.history.last.at, DateTime.utc(2026, 12, 7, 14));
    });

    test('verification needs a reviewed report, another reviewer and a full citation', () {
      expect(submitted.verify(reviewer: 'B', citation: citation, at: t0).refusal, ModerationRefusal.wrongStatus);
      final reviewed = submitted.review(reviewer: 'A', reasons: [ReviewReason.indicatorsPresent], residualClean: true, at: t0).record!;
      expect(reviewed.verify(reviewer: 'A', citation: citation, at: t0).refusal, ModerationRefusal.sameReviewer);
      final incomplete = SourceCitation(publisher: 'P', title: '', publishedOn: null, retrievedOn: DateTime.utc(2026), reference: 'r');
      expect(reviewed.verify(reviewer: 'B', citation: incomplete, at: t0).refusal, ModerationRefusal.incompleteCitation);
      final verified = reviewed.verify(reviewer: 'B', citation: citation, at: t0).record!;
      expect(verified.tier, TrustTier.verifiedIntelligence);
      expect(verified.citation, same(citation));
      expect(verified.verifiedBy, 'B');
      expect(verified.history.last.provenance.origin.name, 'publishedSource');
    });

    test('a rejection needs a note and leaves no tier', () {
      expect(submitted.reject(reviewer: 'A', note: ' ', at: t0).refusal, ModerationRefusal.noNote);
      final rejected = submitted.reject(reviewer: 'A', note: 'not a scam', at: t0).record!;
      expect(rejected.tier, isNull);
      expect(rejected.rejectionNote, 'not a scam');
      expect(rejected.reject(reviewer: 'A', note: 'again', at: t0).refusal, ModerationRefusal.wrongStatus);
    });
  });

  group('the development queue', () {
    DevReportQueue queue() => DevReportQueue(highImpactHosts: {'gov-services.example'});

    test('a submission is queued unverified', () {
      final q = queue();
      final result = q.submit(report(parcel), t0);
      expect(result, isA<SubmissionAccepted>());
      expect(q.entries.single.record.tier, TrustTier.unverifiedCommunityReport);
    });

    test('refusals queue nothing (SC-02)', () {
      final q = queue();
      expect((q.submit(report('[phone removed] שלום'), t0) as SubmissionRefused).reason, SubmissionRefusal.tooLittleContent);
      expect((q.submit(report('x' * 2001), t0) as SubmissionRefused).reason, SubmissionRefusal.tooLong);
      expect(q.entries, isEmpty);
    });

    test('a report still holding a personal detail is refused', () {
      final q = queue();
      final r = report(parcel);
      final tampered = report('$parcel 050-0000123', keep: {'050-0000123'});
      // The kept phone is allowed; an unkept one typed back in is not.
      expect(q.submit(tampered, t0), isA<SubmissionAccepted>());
      final raw = report(parcel);
      final leaky = DevReportQueue().guard.check(
            // A report whose text was changed after composing.
            _withText(raw, '${r.text} ת"ז 123456782'),
            t0,
          );
      expect(leaky, SubmissionRefusal.unresolvedPersonalDetails);
    });

    test('rate limits: 3 per 10 minutes, 10 per day, per reporter', () {
      final q = queue();
      for (var i = 0; i < 3; i++) {
        expect(q.submit(report(parcel, seed: i), t0.add(Duration(minutes: i))), isA<SubmissionAccepted>());
      }
      expect((q.submit(report(parcel, seed: 9), t0.add(const Duration(minutes: 5))) as SubmissionRefused).reason, SubmissionRefusal.rateLimitShort);
      expect(q.submit(report(parcel, seed: 9, reporter: 'other'), t0.add(const Duration(minutes: 5))), isA<SubmissionAccepted>(), reason: 'limits are per reporter');
      var at = t0.add(const Duration(minutes: 11));
      for (var i = 0; i < 7; i++) {
        expect(q.submit(report(parcel, seed: 20 + i), at), isA<SubmissionAccepted>(), reason: 'submission ${4 + i}');
        at = at.add(const Duration(minutes: 11));
      }
      expect((q.submit(report(parcel, seed: 99), at) as SubmissionRefused).reason, SubmissionRefusal.rateLimitDaily);
      expect(q.submit(report(parcel, seed: 100), t0.add(const Duration(hours: 25))), isA<SubmissionAccepted>());
    });

    test('duplicates: the same reporter is flagged and counted once', () {
      final q = queue()
        ..submit(report(parcel, reporter: 'r1'), t0)
        ..submit(report(parcel, seed: 2, reporter: 'r1'), t0.add(const Duration(minutes: 1)))
        ..submit(report(parcelVariant, seed: 3, reporter: 'r2'), t0.add(const Duration(minutes: 2)));
      final second = q.entries[1];
      expect(second.flags, contains(AbuseFlag.repeatFromSameReporter));
      expect(second.duplicates.single.kind, DuplicateKind.exact);
      expect(q.entries[2].duplicates.map((d) => d.kind), everyElement(DuplicateKind.near));
      final campaign = q.campaigns().single;
      expect(campaign.reportCount, 3);
      expect(campaign.distinctReporters, 2);
      expect(campaign.reportersByTier[TrustTier.unverifiedCommunityReport], 2);
    });

    test('counts never change a tier (FR-28-11)', () {
      final q = queue();
      for (var i = 0; i < 40; i++) {
        q.submit(report(parcel, seed: i, reporter: 'r$i'), t0.add(Duration(minutes: i)));
      }
      expect(q.entries.map((e) => e.record.tier).toSet(), {TrustTier.unverifiedCommunityReport});
      final campaign = q.campaigns().single;
      expect(campaign.distinctReporters, 40);
      expect(campaign.reportersByTier[TrustTier.reviewedEvidence], 0);
      expect(campaign.reportersByTier[TrustTier.verifiedIntelligence], 0);
      expect(campaign.flags, contains(AbuseFlag.burst));
    });

    test('a high-impact host is held, and is still reportable', () {
      final q = queue()..submit(report('נדרש עדכון פרטים באזור האישי לפני חסימה: https://login.gov-services.example/x'), t0);
      final entry = q.entries.single;
      expect(entry.record.status, ModerationStatus.held);
      expect(entry.flags, contains(AbuseFlag.highImpactHost));
      final reviewed = q.review(entry.report.reportId, reviewer: 'A', reasons: [ReviewReason.indicatorsPresent], at: t0);
      expect(reviewed.record!.status, ModerationStatus.reviewed);
    });

    test('withdrawal deletes the report and every reference to it', () {
      final q = queue();
      final first = (q.submit(report(parcel, reporter: 'r1'), t0) as SubmissionAccepted).entry;
      q.submit(report(parcelVariant, seed: 2, reporter: 'r2'), t0);
      expect(q.withdraw(first.report.reportId, 'someone-else'), isFalse);
      expect(q.withdraw(first.report.reportId, 'r1'), isTrue);
      expect(q.entryById(first.report.reportId), isNull);
      expect(q.entries.single.duplicates, isEmpty);
    });

    test('synthetic reports cannot be withdrawn, and only synthetic ones can be seeded', () {
      final q = queue();
      final syn = q.addSynthetic(report(parcel, synthetic: true, reporter: 'syn'), t0);
      expect(q.withdraw(syn.report.reportId, 'syn'), isFalse);
      expect(() => q.addSynthetic(report(parcel), t0), throwsArgumentError);
    });

    test('rejected reports leave campaigns and duplicate checks', () {
      final q = queue();
      final a = (q.submit(report(parcel, reporter: 'r1'), t0) as SubmissionAccepted).entry;
      q.reject(a.report.reportId, reviewer: 'A', note: 'test', at: t0);
      expect(q.campaigns(), isEmpty);
      final b = (q.submit(report(parcel, seed: 2, reporter: 'r2'), t0) as SubmissionAccepted).entry;
      expect(b.duplicates, isEmpty);
    });

    test('the residual scan is run on review', () {
      final q = queue();
      final entry = q.addSynthetic(_withText(report(parcel, synthetic: true), '$parcel ת"ז 123456782'), t0);
      expect(
        q.review(entry.report.reportId, reviewer: 'A', reasons: [ReviewReason.indicatorsPresent], at: t0).refusal,
        ModerationRefusal.residualNotClean,
      );
    });
  });
}

/// [original] with its text replaced, as if changed after composing.
CommunityReport _withText(CommunityReport original, String text) =>
    CommunityReport(
      reportId: original.reportId,
      createdAtHour: original.createdAtHour,
      text: text,
      channel: original.channel,
      claimedSender: original.claimedSender,
      receivedWindow: original.receivedWindow,
      indicators: original.indicators,
      removals: original.removals,
      keptItems: original.keptItems,
      userEdited: true,
      consent: original.consent,
      reporter: original.reporter,
      clientVersion: original.clientVersion,
      synthetic: original.synthetic,
    );
