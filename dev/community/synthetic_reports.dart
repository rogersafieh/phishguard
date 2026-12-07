// Feature 008, T827: SYNTHETIC reports for the development moderation tool
// (FR-28-16; constitution, FR-28 clause 10).
//
// Every report here is invented, marked `synthetic: true`, and shown with a
// "synthetic" label wherever it appears. Hosts use reserved names only
// (`.example`, `.test`, `.invalid`); phone numbers are fabricated
// (050-00000xx). Nothing here describes a real campaign, organisation or
// person, and nothing here may be used as intelligence.
//
// The set is designed so the grouping can be checked (synthetic_seed_test):
// campaign A (parcel customs fee, 4 reports, 3 reporters, one of each tier,
// one repeat), B (traffic fine, 2), C (bank lock-out linked by a kept phone,
// 2), D (a high-impact host, held), and singletons E and G; F is rejected.
//
// It lives under dev/, outside lib/, like the FR-27 harness's synthetic pack:
// no build of the app contains it. The development entry point next to it
// (dev/community/main.dart) and the tests inject it into the queue.

import 'package:phishguard/domain/community/dev_queue.dart';
import 'package:phishguard/domain/community/moderation.dart';
import 'package:phishguard/domain/community/report.dart';
import 'package:phishguard/domain/community/sensitive_info.dart';
import 'package:phishguard/features/community/community_providers.dart';

/// The day the synthetic reports are dated (UTC).
final DateTime kSyntheticDay = DateTime.utc(2026, 12, 7);

class _Seed {
  const _Seed(
    this.id,
    this.reporter,
    this.hour,
    this.text, {
    this.channel = ReportChannel.sms,
    this.claimedSender,
    this.removals = const <SensitiveCategory, int>{},
    this.kept = const <KeptItem>[],
  });

  final String id;
  final String reporter;
  final int hour;
  final String text;
  final ReportChannel channel;
  final String? claimedSender;
  final Map<SensitiveCategory, int> removals;
  final List<KeptItem> kept;
}

const Map<SensitiveCategory, int> _path = {SensitiveCategory.linkPath: 1};

const List<_Seed> _seeds = <_Seed>[
  _Seed(
    'syn-a1',
    'syn-reporter-01',
    6,
    'החבילה שלך מעוכבת במכס. לשחרור יש לשלם 12.90 ש"ח עד היום: '
        'https://parcel-il.example/[נתיב קישור הוסר]',
    claimedSender: 'דואר',
    removals: _path,
  ),
  _Seed(
    'syn-a2',
    'syn-reporter-02',
    7,
    'החבילה שלך מעוכבת במכס. לשחרור יש לשלם 9.90 ש"ח עד היום בערב: '
        'https://parcel-il.example/[נתיב קישור הוסר]',
    claimedSender: 'דואר',
    removals: _path,
  ),
  _Seed(
    'syn-a3',
    'syn-reporter-01',
    7,
    'החבילה שלך מעוכבת במכס. לשחרור יש לשלם 12.90 ש"ח עד היום: '
        'https://parcel-il.example/[נתיב קישור הוסר]',
    claimedSender: 'דואר',
    removals: _path,
  ),
  _Seed(
    'syn-a4',
    'syn-reporter-03',
    8,
    'Your parcel is held at customs. Pay 12.90 ILS today to release it: '
        'https://parcel-il.example/[link path removed]',
    claimedSender: 'Post',
    removals: _path,
  ),
  _Seed(
    'syn-b1',
    'syn-reporter-04',
    8,
    'דוח תנועה על סך 250 ש"ח טרם שולם. כדי להימנע מעיקול שלמו כאן: '
        'https://pay-fine.test/[נתיב קישור הוסר]',
    removals: _path,
  ),
  _Seed(
    'syn-b2',
    'syn-reporter-05',
    9,
    'התראה אחרונה: קנס חניה לא שולם. לתשלום מהיר: '
        'https://pay-fine.test/[נתיב קישור הוסר]',
    removals: _path,
  ),
  _Seed(
    'syn-c1',
    'syn-reporter-06',
    9,
    'הודעה מהבנק: חשבונך נחסם עקב פעילות חריגה. להסרת החסימה התקשרו '
        '050-0000001 ומסרו את [קוד הוסר]',
    claimedSender: 'הבנק',
    removals: {SensitiveCategory.oneTimeCode: 1},
    kept: [KeptItem(category: SensitiveCategory.phone, value: '050-0000001')],
  ),
  _Seed(
    'syn-c2',
    'syn-reporter-07',
    10,
    'שלום [שם הוסר], חשבונך הוגבל זמנית. לשחרור החסימה התקשרו מיד '
        '050-0000001',
    channel: ReportChannel.whatsapp,
    removals: {SensitiveCategory.personName: 1},
    kept: [KeptItem(category: SensitiveCategory.phone, value: '050-0000001')],
  ),
  _Seed(
    'syn-d1',
    'syn-reporter-08',
    10,
    'נדרש עדכון פרטים באזור האישי לפני חסימת השירות: '
        'https://gov-services.example/[נתיב קישור הוסר]',
    removals: _path,
  ),
  _Seed(
    'syn-e1',
    'syn-reporter-09',
    11,
    'Hi [name removed]! Earn 1,500 ILS a day working from home. '
        'Message us now: https://easy-jobs.invalid',
    channel: ReportChannel.whatsapp,
    removals: {SensitiveCategory.personName: 1},
  ),
  _Seed(
    'syn-f1',
    'syn-reporter-10',
    11,
    'תזכורת: התור שלך למרפאה נקבע למחר בשעה 10:00. לביטול השיבו 1.',
  ),
  _Seed(
    'syn-g1',
    'syn-reporter-11',
    12,
    'Guaranteed 30% monthly returns on crypto. Spots are limited, join now: '
        'https://crypto-gain.example/[link path removed]',
    channel: ReportChannel.socialMedia,
    removals: _path,
  ),
];

/// The synthetic citation used to verify report `syn-a4`.
final SourceCitation kSyntheticCitation = SourceCitation(
  publisher: 'Synthetic Postal Service (test data)',
  title: 'Warning: fake customs-fee messages (synthetic)',
  publishedOn: DateTime.utc(2026, 11, 30),
  retrievedOn: DateTime.utc(2026, 12, 7),
  reference: 'https://postal.example/warnings/customs-fee',
  synthetic: true,
);

/// The synthetic reports, in queue order.
List<CommunityReport> syntheticReports() => <CommunityReport>[
      for (final s in _seeds)
        CommunityReport(
          reportId: s.id,
          createdAtHour: kSyntheticDay.add(Duration(hours: s.hour)),
          text: s.text,
          channel: s.channel,
          claimedSender: s.claimedSender,
          receivedWindow: ReceivedWindow.today,
          indicators: extractIndicators(
            s.text,
            s.kept,
            kSyntheticDay.add(Duration(hours: s.hour)),
          ),
          removals: s.removals,
          keptItems: s.kept,
          userEdited: false,
          consent: ConsentRecord(
            textVersion: kConsentTextVersion,
            destination: ReportDestination.localDevQueue,
            atHour: kSyntheticDay.add(Duration(hours: s.hour)),
          ),
          reporter: s.reporter,
          clientVersion: 'synthetic',
          synthetic: true,
        ),
    ];

/// A development queue holding the synthetic reports and their designed
/// moderation decisions.
DevReportQueue seededDevQueue() {
  final queue = DevReportQueue(highImpactHosts: kDevHighImpactHosts);
  for (final report in syntheticReports()) {
    queue.addSynthetic(report, report.createdAtHour);
  }
  final at = kSyntheticDay.add(const Duration(hours: 13));
  queue
    ..review(
      'syn-a2',
      reviewer: kReviewerA,
      reasons: const [
        ReviewReason.matchesKnownPattern,
        ReviewReason.indicatorsPresent,
      ],
      at: at,
    )
    ..review(
      'syn-a4',
      reviewer: kReviewerA,
      reasons: const [
        ReviewReason.indicatorsPresent,
        ReviewReason.consistentReports,
      ],
      at: at,
    )
    ..verify(
      'syn-a4',
      reviewer: kReviewerB,
      citation: kSyntheticCitation,
      at: at,
    )
    ..review(
      'syn-g1',
      reviewer: kReviewerB,
      reasons: const [ReviewReason.matchesKnownPattern],
      at: at,
    )
    ..reject(
      'syn-f1',
      reviewer: kReviewerA,
      note: 'An ordinary appointment reminder, not a scam.',
      at: at,
    );
  return queue;
}
