// Feature 008, T812 and T813: the structured community report, its
// indicators and the provenance of every item (FR-28-08, -09).
//
// What a report never holds (constitution, FR-28 clause 5): the original
// text, a removed value, the install token, a device identifier, location,
// contacts or an exact time. `toJson` is the would-be submission body; tests
// scan it for each of those.

import 'dart:math';

import 'package:phishguard/domain/community/sanitiser.dart';
import 'package:phishguard/domain/community/sensitive_info.dart';

/// The schema version of [CommunityReport.toJson].
const int kReportSchemaVersion = 1;

/// The indicator extractor's version.
const String kExtractorVersion = 'community-indicators-1';

/// The version of the consent wording shown before submission.
const String kConsentTextVersion = 'community-consent-1';

/// The longest report text accepted.
const int kMaxReportLength = 2000;

/// The longest "claimed to be from" accepted.
const int kMaxClaimedSenderLength = 60;

/// Where a report was sent. Only the development queue exists (FR-28-05).
enum ReportDestination {
  /// The in-memory development queue. Nothing leaves the device.
  localDevQueue,
}

/// How the message arrived.
enum ReportChannel {
  /// Text message.
  sms,

  /// WhatsApp.
  whatsapp,

  /// E-mail.
  email,

  /// A phone call.
  phoneCall,

  /// A social network.
  socialMedia,

  /// Anything else.
  other,
}

/// When the message arrived, coarsely (never an exact time).
enum ReceivedWindow {
  /// Today.
  today,

  /// In the last seven days.
  thisWeek,

  /// Earlier.
  earlier,
}

/// Where an item of a report came from (FR-28-09).
enum EvidenceOrigin {
  /// Something the reporter stated (channel, claimed sender, when).
  userStatement,

  /// The text the reporter approved after sanitising and editing.
  userApprovedText,

  /// Derived on the device from the approved text.
  deviceExtraction,

  /// A moderator's decision.
  reviewer,

  /// An authoritative published source cited by a moderator.
  publishedSource,
}

/// The origin, method and version of one item.
class Provenance {
  /// Creates a provenance record.
  const Provenance({
    required this.origin,
    required this.method,
    required this.version,
    required this.at,
  });

  /// Where the item came from.
  final EvidenceOrigin origin;

  /// What produced it, for example `report-form` or `indicator-extractor`.
  final String method;

  /// The version of that method.
  final String version;

  /// When, truncated to the hour (UTC).
  final DateTime at;

  /// The serialised form.
  Map<String, Object> toJson() => <String, Object>{
        'origin': origin.name,
        'method': method,
        'version': version,
        'at': at.toIso8601String(),
      };
}

/// What kind of indicator.
enum IndicatorKind {
  /// A link's host.
  host,

  /// A phone number the reporter kept as the sender's.
  phone,

  /// An e-mail address the reporter kept as the sender's.
  email,
}

/// A value that can link reports to one campaign.
class Indicator {
  /// Creates an indicator.
  const Indicator({
    required this.kind,
    required this.value,
    required this.provenance,
  });

  /// The kind.
  final IndicatorKind kind;

  /// The normalised value (research R5 and data-model.md).
  final String value;

  /// Always on-device extraction from the approved text.
  final Provenance provenance;

  /// A key unique per kind and value.
  String get key => '${kind.name}:$value';

  /// The serialised form.
  Map<String, Object> toJson() => <String, Object>{
        'kind': kind.name,
        'value': value,
        'provenance': provenance.toJson(),
      };
}

/// A personal detail the reporter kept, stating it belongs to the sender.
class KeptItem {
  /// Creates a kept item.
  const KeptItem({required this.category, required this.value});

  /// Its category (phone, e-mail or link path only).
  final SensitiveCategory category;

  /// Its value, which also appears in the approved text.
  final String value;

  /// The serialised form.
  Map<String, Object> toJson() =>
      <String, Object>{'category': category.name, 'value': value};
}

/// The record of the reporter's one consent.
class ConsentRecord {
  /// Creates a consent record.
  const ConsentRecord({
    required this.textVersion,
    required this.destination,
    required this.atHour,
  });

  /// The version of the consent wording shown.
  final String textVersion;

  /// Where the report went.
  final ReportDestination destination;

  /// When, truncated to the hour.
  final DateTime atHour;

  /// The serialised form.
  Map<String, Object> toJson() => <String, Object>{
        'textVersion': textVersion,
        'destination': destination.name,
        'atHour': atHour.toIso8601String(),
      };
}

/// What one item of a report is.
enum ReportItemKind {
  /// The approved text.
  text,

  /// The channel.
  channel,

  /// Who the message claimed to be from.
  claimedSender,

  /// When it arrived.
  receivedWindow,

  /// An indicator.
  indicator,

  /// What was removed (categories and counts).
  removals,
}

/// One item of a report, with its provenance (FR-28-09).
class ReportItem {
  /// Creates an item.
  const ReportItem({
    required this.kind,
    required this.value,
    required this.provenance,
  });

  /// What it is.
  final ReportItemKind kind;

  /// Its value, as inert text.
  final String value;

  /// Where it came from.
  final Provenance provenance;
}

/// Truncates [time] to the hour, in UTC.
DateTime truncateToHour(DateTime time) {
  final utc = time.toUtc();
  return DateTime.utc(utc.year, utc.month, utc.day, utc.hour);
}

/// A random identifier: 128 bits as 32 hex characters.
String randomId(Random random) {
  final buffer = StringBuffer();
  for (var i = 0; i < 16; i++) {
    buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

/// A voluntary, sanitised community scam report (FR-28).
class CommunityReport {
  /// Creates a report. Prefer [CommunityReport.compose].
  const CommunityReport({
    required this.reportId,
    required this.createdAtHour,
    required this.text,
    required this.channel,
    required this.claimedSender,
    required this.receivedWindow,
    required this.indicators,
    required this.removals,
    required this.keptItems,
    required this.userEdited,
    required this.consent,
    required this.reporter,
    required this.clientVersion,
    this.synthetic = false,
  });

  /// Builds a report from what the reporter approved.
  ///
  /// [text] and [claimedSender] are the sanitised versions the user saw.
  /// Indicators come from [text] only. Times are truncated to the hour.
  factory CommunityReport.compose({
    required Random random,
    required DateTime now,
    required String text,
    required ReportChannel channel,
    required String? claimedSender,
    required ReceivedWindow receivedWindow,
    required Map<SensitiveCategory, int> removals,
    required List<KeptItem> keptItems,
    required bool userEdited,
    required String reporter,
    required String clientVersion,
    bool synthetic = false,
  }) {
    final hour = truncateToHour(now);
    final sender = claimedSender?.trim();
    return CommunityReport(
      reportId: randomId(random),
      createdAtHour: hour,
      text: text,
      channel: channel,
      claimedSender: sender == null || sender.isEmpty ? null : sender,
      receivedWindow: receivedWindow,
      indicators: extractIndicators(text, keptItems, hour),
      removals: Map.unmodifiable(removals),
      keptItems: List.unmodifiable(keptItems),
      userEdited: userEdited,
      consent: ConsentRecord(
        textVersion: kConsentTextVersion,
        destination: ReportDestination.localDevQueue,
        atHour: hour,
      ),
      reporter: reporter,
      clientVersion: clientVersion,
      synthetic: synthetic,
    );
  }

  /// A random identifier.
  final String reportId;

  /// When it was created, truncated to the hour (UTC).
  final DateTime createdAtHour;

  /// The approved, sanitised text.
  final String text;

  /// How the message arrived.
  final ReportChannel channel;

  /// Who it claimed to be from, sanitised, or null.
  final String? claimedSender;

  /// When it arrived, coarsely.
  final ReceivedWindow receivedWindow;

  /// Indicators extracted on the device from [text].
  final List<Indicator> indicators;

  /// How many items of each category were removed (never their values).
  final Map<SensitiveCategory, int> removals;

  /// What the reporter kept as the sender's.
  final List<KeptItem> keptItems;

  /// Whether the reporter edited the sanitised text.
  final bool userEdited;

  /// The reporter's consent.
  final ConsentRecord consent;

  /// The reporter's random pseudonym (never the install token).
  final String reporter;

  /// The app version that composed it.
  final String clientVersion;

  /// Whether this is synthetic test data (FR-28-16).
  final bool synthetic;

  /// The kept values, for the residual scan.
  Set<String> get keptValues => {for (final k in keptItems) k.value};

  /// Every item with its provenance (FR-28-09).
  List<ReportItem> items() {
    final statement = Provenance(
      origin: EvidenceOrigin.userStatement,
      method: 'report-form',
      version: clientVersion,
      at: createdAtHour,
    );
    final approved = Provenance(
      origin: EvidenceOrigin.userApprovedText,
      method: userEdited ? 'sanitiser+user-edit' : 'sanitiser',
      version: kDetectorVersion,
      at: createdAtHour,
    );
    final sender = claimedSender;
    return <ReportItem>[
      ReportItem(kind: ReportItemKind.text, value: text, provenance: approved),
      ReportItem(
        kind: ReportItemKind.channel,
        value: channel.name,
        provenance: statement,
      ),
      if (sender != null)
        ReportItem(
          kind: ReportItemKind.claimedSender,
          value: sender,
          provenance: statement,
        ),
      ReportItem(
        kind: ReportItemKind.receivedWindow,
        value: receivedWindow.name,
        provenance: statement,
      ),
      for (final indicator in indicators)
        ReportItem(
          kind: ReportItemKind.indicator,
          value: indicator.value,
          provenance: indicator.provenance,
        ),
      ReportItem(
        kind: ReportItemKind.removals,
        value: [
          for (final e in removals.entries) '${e.key.name}:${e.value}',
        ].join(', '),
        provenance: Provenance(
          origin: EvidenceOrigin.deviceExtraction,
          method: 'sanitiser',
          version: kDetectorVersion,
          at: createdAtHour,
        ),
      ),
    ];
  }

  /// The would-be submission body (schema [kReportSchemaVersion]).
  Map<String, Object?> toJson() => <String, Object?>{
        'schemaVersion': kReportSchemaVersion,
        'reportId': reportId,
        'createdAtHour': createdAtHour.toIso8601String(),
        'text': text,
        'channel': channel.name,
        'claimedSender': claimedSender,
        'receivedWindow': receivedWindow.name,
        'indicators': [for (final i in indicators) i.toJson()],
        'removals': {for (final e in removals.entries) e.key.name: e.value},
        'keptItems': [for (final k in keptItems) k.toJson()],
        'userEdited': userEdited,
        'consent': consent.toJson(),
        'reporter': reporter,
        'provenance': <String, Object>{
          'origin': synthetic ? 'synthetic' : 'communitySubmission',
          'collectedVia': 'inAppReportFlow',
          'clientVersion': clientVersion,
          'detectorVersion': kDetectorVersion,
          'extractorVersion': kExtractorVersion,
        },
        'synthetic': synthetic,
      };
}

/// Extracts indicators from the approved [text]: every link's host, and the
/// phones and e-mails the reporter kept (FR-28-08).
List<Indicator> extractIndicators(
  String text,
  List<KeptItem> keptItems,
  DateTime atHour,
) {
  final provenance = Provenance(
    origin: EvidenceOrigin.deviceExtraction,
    method: 'indicator-extractor',
    version: kExtractorVersion,
    at: atHour,
  );
  final seen = <String>{};
  final indicators = <Indicator>[];
  void add(IndicatorKind kind, String value) {
    if (value.isEmpty || !seen.add('${kind.name}:$value')) {
      return;
    }
    indicators.add(Indicator(kind: kind, value: value, provenance: provenance));
  }

  for (final link in findLinks(text)) {
    add(IndicatorKind.host, normaliseHost(link.host));
  }
  for (final kept in keptItems) {
    if (!text.contains(kept.value)) {
      continue;
    }
    switch (kept.category) {
      case SensitiveCategory.phone:
        add(IndicatorKind.phone, normalisePhone(kept.value));
      case SensitiveCategory.email:
        add(IndicatorKind.email, kept.value.toLowerCase());
      case SensitiveCategory.israeliId ||
            SensitiveCategory.paymentCard ||
            SensitiveCategory.bankAccount ||
            SensitiveCategory.oneTimeCode ||
            SensitiveCategory.personName ||
            SensitiveCategory.vehiclePlate ||
            SensitiveCategory.linkQuery ||
            SensitiveCategory.linkPath:
        // Not indicators: a kept link path stays in the text only.
        break;
    }
  }
  return List.unmodifiable(indicators);
}

/// Lowercases a host and removes a trailing dot and a leading `www.`.
///
/// Hosts are compared as written: no IDNA conversion (a stated limitation of
/// the development grouping).
String normaliseHost(String host) {
  var h = host.toLowerCase();
  while (h.endsWith('.')) {
    h = h.substring(0, h.length - 1);
  }
  if (h.startsWith('www.')) {
    h = h.substring(4);
  }
  return h;
}

/// Reduces a phone number to digits; an Israeli `+972` becomes a leading 0,
/// and other international numbers keep their `+`.
String normalisePhone(String phone) {
  final digits = phone.replaceAll(RegExp(r'[^\d*]'), '');
  final trimmed = phone.trimLeft();
  if (trimmed.startsWith('+972')) {
    return '0${digits.substring(3)}';
  }
  if (trimmed.startsWith('+')) {
    return '+$digits';
  }
  return digits;
}

/// Sanitises a "claimed to be from" value with the same detector, and caps
/// its length.
String sanitiseClaimedSender(
  String value,
  Sanitiser sanitiser,
  PlaceholderFor placeholder,
) {
  final clean = sanitiser.sanitise(value.trim(), placeholder: placeholder).text;
  return clean.length <= kMaxClaimedSenderLength
      ? clean
      : clean.substring(0, kMaxClaimedSenderLength);
}
