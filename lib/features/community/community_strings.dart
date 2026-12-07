// Feature 008: localised words for the community domain's enums (FR-28-19).
//
// The domain stays free of localisation; these functions are its only
// bridge to the ARB strings.

import 'package:phishguard/domain/community/abuse.dart';
import 'package:phishguard/domain/community/moderation.dart';
import 'package:phishguard/domain/community/report.dart';
import 'package:phishguard/domain/community/sensitive_info.dart';
import 'package:phishguard/features/community/community_providers.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The category's name.
String categoryName(AppLocalizations l10n, SensitiveCategory c) => switch (c) {
      SensitiveCategory.israeliId => l10n.communityCategoryIsraeliId,
      SensitiveCategory.paymentCard => l10n.communityCategoryPaymentCard,
      SensitiveCategory.bankAccount => l10n.communityCategoryBankAccount,
      SensitiveCategory.oneTimeCode => l10n.communityCategoryOneTimeCode,
      SensitiveCategory.personName => l10n.communityCategoryPersonName,
      SensitiveCategory.vehiclePlate => l10n.communityCategoryVehiclePlate,
      SensitiveCategory.linkQuery => l10n.communityCategoryLinkQuery,
      SensitiveCategory.phone => l10n.communityCategoryPhone,
      SensitiveCategory.email => l10n.communityCategoryEmail,
      SensitiveCategory.linkPath => l10n.communityCategoryLinkPath,
    };

/// The placeholder written in place of a removed item.
String placeholderFor(AppLocalizations l10n, SensitiveCategory c) =>
    switch (c) {
      SensitiveCategory.israeliId => l10n.communityPlaceholderIsraeliId,
      SensitiveCategory.paymentCard => l10n.communityPlaceholderPaymentCard,
      SensitiveCategory.bankAccount => l10n.communityPlaceholderBankAccount,
      SensitiveCategory.oneTimeCode => l10n.communityPlaceholderOneTimeCode,
      SensitiveCategory.personName => l10n.communityPlaceholderPersonName,
      SensitiveCategory.vehiclePlate => l10n.communityPlaceholderVehiclePlate,
      SensitiveCategory.linkQuery => l10n.communityPlaceholderLinkQuery,
      SensitiveCategory.phone => l10n.communityPlaceholderPhone,
      SensitiveCategory.email => l10n.communityPlaceholderEmail,
      SensitiveCategory.linkPath => l10n.communityPlaceholderLinkPath,
    };

/// The channel's name.
String channelName(AppLocalizations l10n, ReportChannel c) => switch (c) {
      ReportChannel.sms => l10n.communityChannelSms,
      ReportChannel.whatsapp => l10n.communityChannelWhatsapp,
      ReportChannel.email => l10n.communityChannelEmail,
      ReportChannel.phoneCall => l10n.communityChannelPhoneCall,
      ReportChannel.socialMedia => l10n.communityChannelSocialMedia,
      ReportChannel.other => l10n.communityChannelOther,
    };

/// The received window's name.
String windowName(AppLocalizations l10n, ReceivedWindow w) => switch (w) {
      ReceivedWindow.today => l10n.communityWindowToday,
      ReceivedWindow.thisWeek => l10n.communityWindowThisWeek,
      ReceivedWindow.earlier => l10n.communityWindowEarlier,
    };

/// Why a submission was refused.
String refusalText(AppLocalizations l10n, SubmissionRefusal r) => switch (r) {
      SubmissionRefusal.tooLittleContent => l10n.communityRefusedTooLittle,
      SubmissionRefusal.tooLong => l10n.communityRefusedTooLong,
      SubmissionRefusal.unresolvedPersonalDetails =>
        l10n.communityRefusedUnresolved,
      SubmissionRefusal.rateLimitShort => l10n.communityRefusedRateShort,
      SubmissionRefusal.rateLimitDaily => l10n.communityRefusedRateDaily,
    };

/// Why a moderation step was refused.
String moderationRefusalText(AppLocalizations l10n, ModerationRefusal r) =>
    switch (r) {
      ModerationRefusal.wrongStatus => l10n.moderationRefusedWrongStatus,
      ModerationRefusal.noReviewer => l10n.moderationRefusedNoReviewer,
      ModerationRefusal.noReasons => l10n.moderationRefusedNoReasons,
      ModerationRefusal.residualNotClean => l10n.moderationRefusedResidual,
      ModerationRefusal.sameReviewer => l10n.moderationRefusedSameReviewer,
      ModerationRefusal.incompleteCitation =>
        l10n.moderationRefusedIncompleteCitation,
      ModerationRefusal.noNote => l10n.moderationRefusedNoNote,
    };

/// A review reason's wording.
String reasonText(AppLocalizations l10n, ReviewReason r) => switch (r) {
      ReviewReason.matchesKnownPattern =>
        l10n.moderationReasonMatchesKnownPattern,
      ReviewReason.indicatorsPresent => l10n.moderationReasonIndicatorsPresent,
      ReviewReason.consistentReports => l10n.moderationReasonConsistentReports,
      ReviewReason.personalDetailsChecked =>
        l10n.moderationReasonPersonalDetailsChecked,
    };

/// The provenance origin's wording.
String originText(AppLocalizations l10n, EvidenceOrigin o) => switch (o) {
      EvidenceOrigin.userStatement => l10n.moderationOriginUserStatement,
      EvidenceOrigin.userApprovedText => l10n.moderationOriginUserApprovedText,
      EvidenceOrigin.deviceExtraction => l10n.moderationOriginDeviceExtraction,
      EvidenceOrigin.reviewer => l10n.moderationOriginReviewer,
      EvidenceOrigin.publishedSource => l10n.moderationOriginPublishedSource,
    };

/// The reviewer's display name; synthetic reviewers are localised.
String reviewerName(AppLocalizations l10n, String? reviewer) =>
    switch (reviewer) {
      kReviewerA => l10n.moderationReviewerA,
      kReviewerB => l10n.moderationReviewerB,
      null => '',
      _ => reviewer,
    };

/// A date as YYYY-MM-DD, or an empty string.
String isoDate(DateTime? date) => date == null
    ? ''
    : '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';

/// An hour as YYYY-MM-DD HH:00 UTC.
String isoHour(DateTime time) {
  final utc = time.toUtc();
  return '${isoDate(utc)} ${utc.hour.toString().padLeft(2, '0')}:00 UTC';
}
