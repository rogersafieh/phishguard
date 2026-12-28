/// Feature 017 (FR-35, PRD Amendment 010): builds the text of a report draft.
///
/// Pure Dart: no Flutter, no network, no storage. The text is made from what
/// the user typed and fixed sentences, nothing else. Digit runs that look like
/// a card or an ID number are masked, and a link is written so it cannot be
/// tapped by mistake. The result is a draft for the user to read, not a
/// complaint (Constitution IV).
library;

import 'package:phishguard/domain/guide/scam_types.dart';
import 'package:phishguard/domain/learn/localized_text.dart';
import 'package:phishguard/domain/report_draft/incident_content.dart';

/// How the scammer made contact.
enum IncidentChannel {
  /// A text message.
  sms,

  /// A WhatsApp message.
  whatsapp,

  /// A phone call.
  call,

  /// An email.
  email,

  /// Something else.
  other,
}

/// What the user did after the contact. Several may apply.
enum IncidentAction {
  /// Opened a link.
  clickedLink,

  /// Installed an app.
  installedApp,

  /// Gave personal details (name, ID number, address).
  gaveDetails,

  /// Typed credit card details.
  enteredCard,

  /// Gave a one-time code or a password.
  gaveCode,

  /// Sent money.
  sentMoney,
}

/// The id used for an incident that fits none of the scam types in the guide.
const String kOtherIncidentType = 'other';

/// The longest sender number or address kept.
const int kMaxSenderLength = 100;

/// The longest link kept.
const int kMaxLinkLength = 200;

/// The longest free description kept.
const int kMaxDescriptionLength = 600;

/// Maximum digits before the decimal point.
const int kMaxAmountDigits = 9;

/// What the user entered.
class IncidentInput {
  /// Creates the input; every field has a safe default.
  const IncidentInput({
    required this.date,
    this.typeId = kOtherIncidentType,
    this.channel = IncidentChannel.sms,
    this.actions = const <IncidentAction>{},
    this.amount = '',
    this.sender = '',
    this.link = '',
    this.description = '',
  });

  /// The day it happened.
  final DateTime date;

  /// A scam type id from the guide, or [kOtherIncidentType].
  final String typeId;

  /// How contact was made.
  final IncidentChannel channel;

  /// What the user did.
  final Set<IncidentAction> actions;

  /// Money paid, in shekels with optional agorot, or empty.
  final String amount;

  /// The sender's number or address, or empty.
  final String sender;

  /// A link that appeared, or empty.
  final String link;

  /// The user's own words, or empty.
  final String description;

  /// A copy with some fields changed.
  IncidentInput copyWith({
    DateTime? date,
    String? typeId,
    IncidentChannel? channel,
    Set<IncidentAction>? actions,
    String? amount,
    String? sender,
    String? link,
    String? description,
  }) {
    return IncidentInput(
      date: date ?? this.date,
      typeId: typeId ?? this.typeId,
      channel: channel ?? this.channel,
      actions: actions ?? this.actions,
      amount: amount ?? this.amount,
      sender: sender ?? this.sender,
      link: link ?? this.link,
      description: description ?? this.description,
    );
  }
}

/// Builds the draft for [input] in [languageCode] (`en`, otherwise Hebrew).
String buildIncidentDraft(IncidentInput input, {required String languageCode}) {
  final typeName = incidentTypeName(input.typeId);
  final channelName = kIncidentChannelName[input.channel]!;
  final lines = <String>[
    kDraftTitle.of(languageCode),
    kDraftNote.of(languageCode),
    '',
    '${kDraftDateLabel.of(languageCode)}: ${formatDraftDate(input.date)}',
    '${kDraftTypeLabel.of(languageCode)}: ${typeName.of(languageCode)}',
    '${kDraftChannelLabel.of(languageCode)}: ${channelName.of(languageCode)}',
  ];

  final sender = maskSensitiveDigits(
    cleanDraftText(input.sender, kMaxSenderLength),
    languageCode: languageCode,
  );
  if (sender.isNotEmpty) {
    final shown = _hasLetters.hasMatch(sender) ? defang(sender) : sender;
    lines.add('${kDraftSenderLabel.of(languageCode)}: $shown');
  }
  final link = maskSensitiveDigits(
    cleanDraftText(input.link, kMaxLinkLength),
    languageCode: languageCode,
  );
  if (link.isNotEmpty) {
    lines.add('${kDraftLinkLabel.of(languageCode)}: ${defang(link)}');
  }

  lines
    ..add('')
    ..add('${kDraftHappenedLabel.of(languageCode)}:');
  if (input.actions.isEmpty) {
    lines.add('• ${kDraftNothingDone.of(languageCode)}');
  } else {
    for (final action in IncidentAction.values) {
      if (input.actions.contains(action)) {
        lines.add('• ${kIncidentActionText[action]!.of(languageCode)}');
      }
    }
  }

  final amount = cleanAmount(input.amount);
  if (amount != null && amount.isNotEmpty) {
    lines.add('${kDraftAmountLabel.of(languageCode)}: $amount ₪');
  }

  final description = maskSensitiveDigits(
    cleanDraftText(input.description, kMaxDescriptionLength, keepLines: true),
    languageCode: languageCode,
  );
  if (description.isNotEmpty) {
    lines
      ..add('')
      ..add('${kDraftDescriptionLabel.of(languageCode)}:')
      ..add(description);
  }

  lines
    ..add('')
    ..add(kDraftFooter.of(languageCode));
  return lines.join('\n');
}

/// The name of a scam type from the guide, or "other".
LocalizedText incidentTypeName(String typeId) {
  for (final type in kScamTypes) {
    if (type.id == typeId) {
      return type.title;
    }
  }
  return kOtherIncidentName;
}

/// `dd.MM.yyyy`.
String formatDraftDate(DateTime date) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(date.day)}.${two(date.month)}.${date.year}';
}

/// Parses an optional shekel amount without rounding or discarding digits.
/// An empty string means no payment. A null result requires a correction.
String? cleanAmount(String value) {
  final text = value.trim();
  if (text.isEmpty) return '';
  final match = _payment.firstMatch(text);
  if (match == null) return null;

  final whole = match[1]!.replaceAll(',', '');
  if (whole.length > kMaxAmountDigits) return null;
  final shekels = int.parse(whole);
  final fraction = match[2];
  if (shekels == 0 && (fraction == null || int.parse(fraction) == 0)) {
    return '';
  }
  if (fraction == null) return '$shekels';
  return '$shekels.${fraction.padRight(2, '0')}';
}

// A comma followed by three digits is a thousands separator. A decimal
// fraction has one or two digits. Reject malformed grouping and mixed text.
final RegExp _payment = RegExp(
  r'^₪?\s*(\d{1,3}(?:,\d{3})+|\d+)(?:[.,](\d{1,2}))?\s*(?:₪|ש"ח|ש״ח)?$',
);

/// Trims [value], removes invisible and direction control characters (a copied
/// message often carries them), cuts it to [maxLength], and (unless
/// [keepLines]) joins it on one line.
String cleanDraftText(String value, int maxLength, {bool keepLines = false}) {
  var text = value.replaceAll(_controls, '');
  text = keepLines
      ? text.replaceAll('\r\n', '\n').replaceAll(RegExp(r'\n{3,}'), '\n\n')
      : text.replaceAll(RegExp(r'\s+'), ' ');
  text = text.trim();
  if (text.length > maxLength) {
    text = text.substring(0, maxLength).trimRight();
  }
  return text;
}

/// Writes a link or address so a messaging app does not make it tappable:
/// `https://a.example/x` becomes `hxxps://a[.]example/x`.
String defang(String value) => value
    .replaceFirst(RegExp('^http', caseSensitive: false), 'hxxp')
    .replaceAll('.', '[.]');

/// Replaces digit runs that look like a card number (13 to 19 digits, with
/// spaces or dashes) or an Israeli ID number (exactly 9 digits) with a note.
///
/// A help, not a guarantee: other personal details stay in the text.
String maskSensitiveDigits(String text, {required String languageCode}) {
  final card = kDraftCardRemoved.of(languageCode);
  final id = kDraftIdRemoved.of(languageCode);
  return text
      .replaceAllMapped(_cardLike, (m) {
        final digits = m.group(0)!.replaceAll(RegExp(r'\D'), '');
        return digits.length >= 13 && digits.length <= 19 ? card : m.group(0)!;
      })
      .replaceAll(_idLike, id);
}

final RegExp _hasLetters = RegExp('[A-Za-z]');

/// Zero-width and direction controls, built from code points so no control
/// character sits in this file.
final RegExp _controls = RegExp(
  '[${String.fromCharCode(0x200B)}-${String.fromCharCode(0x200F)}'
  '${String.fromCharCode(0x202A)}-${String.fromCharCode(0x202E)}'
  '${String.fromCharCode(0x2066)}-${String.fromCharCode(0x2069)}'
  '${String.fromCharCode(0xFEFF)}]',
);

/// A run of digits that may be broken by single spaces or dashes.
final RegExp _cardLike = RegExp(r'(?<!\d)\d(?:[ -]?\d){12,18}(?!\d)');

final RegExp _idLike = RegExp(r'(?<![\d-])\d{9}(?![\d-])');
