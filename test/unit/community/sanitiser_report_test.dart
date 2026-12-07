// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 008, T819: sanitising, the residual scan, indicators and the report
// record (FR-28-04 to -09, SC-01, SC-03). Synthetic data only.

import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/community/report.dart';
import 'package:phishguard/domain/community/sanitiser.dart';
import 'package:phishguard/domain/community/sensitive_info.dart';

import 'support.dart';

const sanitiser = Sanitiser();

// A synthetic message with one planted item of every category.
const planted =
    'שלום דנה, ת"ז 123456782 וכרטיס 4111 1111 1111 1111 חויבו. '
    'IBAN IL620108000000099999999. קוד אימות 482913. רכב 12-345-67. '
    'התקשרו 050-0000123 או כתבו ל-help@parcel-il.example. '
    'שלמו: https://parcel-il.example/pay/fee?id=556';

const plantedValues = <String>[
  'דנה', '123456782', '4111 1111 1111 1111', 'IL620108000000099999999',
  '482913', '12-345-67', '050-0000123', 'help@parcel-il.example', '/pay/fee', '?id=556',
];

void main() {
  group('sanitise', () {
    test('every planted item is replaced; the host stays (SC-01)', () {
      final clean = sanitiser.sanitise(planted, placeholder: enPlaceholder);
      for (final value in plantedValues) {
        expect(clean.text, isNot(contains(value)), reason: value);
      }
      expect(clean.text, contains('https://parcel-il.example/[linkPath removed][linkQuery removed]'));
      expect(clean.removals, {
        SensitiveCategory.personName: 1,
        SensitiveCategory.israeliId: 1,
        SensitiveCategory.paymentCard: 1,
        SensitiveCategory.bankAccount: 1,
        SensitiveCategory.oneTimeCode: 1,
        SensitiveCategory.vehiclePlate: 1,
        SensitiveCategory.phone: 1,
        SensitiveCategory.email: 1,
        SensitiveCategory.linkPath: 1,
        SensitiveCategory.linkQuery: 1,
      });
      expect(clean.removedCount, 10);
      expect(sanitiser.residualIssues(clean.text, const {}), isEmpty,
          reason: 'placeholders are never detected again');
    });

    test('only keepable items can be kept, and only by exact value', () {
      final clean = sanitiser.sanitise(
        planted,
        placeholder: enPlaceholder,
        keep: {'050-0000123', 'help@parcel-il.example', '/pay/fee', '123456782', '482913'},
      );
      expect(clean.text, contains('050-0000123'));
      expect(clean.text, contains('help@parcel-il.example'));
      expect(clean.text, contains('https://parcel-il.example/pay/fee[linkQuery removed]'));
      expect(clean.text, isNot(contains('123456782')), reason: 'IDs are never kept');
      expect(clean.text, isNot(contains('482913')), reason: 'codes are never kept');
      expect(clean.kept, {'050-0000123', 'help@parcel-il.example', '/pay/fee'});
      expect(clean.keepable.map((m) => m.category), [
        SensitiveCategory.phone, SensitiveCategory.email, SensitiveCategory.linkPath,
      ]);
    });

    test('a path that is not keepable stays removed even if asked', () {
      final clean = sanitiser.sanitise(
        'https://parcel-il.example/pay/8812345',
        placeholder: enPlaceholder,
        keep: {'/pay/8812345'},
      );
      expect(clean.text, 'https://parcel-il.example/[linkPath removed]');
    });

    test('the residual scan names what the user typed back in', () {
      final clean = sanitiser.sanitise(planted, placeholder: enPlaceholder);
      final edited = '${clean.text} ועוד מספר 052-0000999 ות"ז 000000018';
      final issues = sanitiser.residualIssues(edited, const {});
      expect(issues.map((m) => m.category), [SensitiveCategory.phone, SensitiveCategory.israeliId]);
    });

    test('content length ignores placeholders', () {
      expect(contentLength('[phone removed] [email removed]'), 0);
      expect(contentLength('שלמו 12.90 [phone removed]'), 8);
    });
  });

  group('report record', () {
    final r = report(planted, keep: {'050-0000123', 'help@parcel-il.example'});

    test('indicators come from the approved text: hosts and kept items', () {
      expect(r.indicators.map((i) => i.key), [
        'host:parcel-il.example',
        'phone:0500000123',
        'email:help@parcel-il.example',
      ]);
      for (final i in r.indicators) {
        expect(i.provenance.origin, EvidenceOrigin.deviceExtraction);
        expect(i.provenance.version, kExtractorVersion);
      }
    });

    test('times are truncated to the hour', () {
      expect(r.createdAtHour, DateTime.utc(2026, 12, 7, 14));
      expect(r.consent.atHour, DateTime.utc(2026, 12, 7, 14));
      expect(r.consent.destination, ReportDestination.localDevQueue);
    });

    test('the serialised report never holds a removed value or an exact time (SC-03)', () {
      final json = jsonEncode(r.toJson());
      for (final value in plantedValues.where((v) => v != '050-0000123' && v != 'help@parcel-il.example')) {
        expect(json, isNot(contains(value)), reason: value);
      }
      expect(json, isNot(contains(planted)));
      expect(json, isNot(contains(':37')), reason: 'no minutes');
      expect(json, isNot(contains('install')));
      for (final key in ['installToken', 'deviceId', 'location', 'contacts', 'originalText', 'ip']) {
        expect(r.toJson().containsKey(key), isFalse, reason: key);
      }
      expect(r.toJson()['schemaVersion'], kReportSchemaVersion);
      expect((r.toJson()['provenance']! as Map)['origin'], 'communitySubmission');
    });

    test('every item states its origin, method and version (FR-28-09)', () {
      final items = r.items();
      expect(items.map((i) => i.kind), containsAll(ReportItemKind.values.where((k) => k != ReportItemKind.claimedSender)));
      expect(items.firstWhere((i) => i.kind == ReportItemKind.text).provenance.origin, EvidenceOrigin.userApprovedText);
      expect(items.firstWhere((i) => i.kind == ReportItemKind.channel).provenance.origin, EvidenceOrigin.userStatement);
      expect(items.firstWhere((i) => i.kind == ReportItemKind.indicator).provenance.origin, EvidenceOrigin.deviceExtraction);
      for (final item in items) {
        expect(item.provenance.method, isNotEmpty);
        expect(item.provenance.version, isNotEmpty);
      }
    });

    test('report ids are random 128-bit hex', () {
      final a = randomId(Random(1));
      final b = randomId(Random(2));
      expect(a, matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(a, isNot(b));
    });

    test('a claimed sender is sanitised and capped', () {
      final sender = sanitiseClaimedSender(
        'דואר ישראל 050-0000123 ${'x' * 80}',
        sanitiser,
        enPlaceholder,
      );
      expect(sender, isNot(contains('050-0000123')));
      expect(sender.length, kMaxClaimedSenderLength);
    });

    test('phones normalise; hosts lose www. and case', () {
      expect(normalisePhone('+972 50 000 0123'), '0500000123');
      expect(normalisePhone('050-0000123'), '0500000123');
      expect(normalisePhone('+44 20 0000 0000'), '+442000000000');
      expect(normalisePhone('*0000'), '*0000');
      expect(normaliseHost('WWW.Parcel-IL.example.'), 'parcel-il.example');
    });
  });
}
