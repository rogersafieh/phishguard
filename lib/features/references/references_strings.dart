// Feature 009, T911: localised words for the reference domain's types
// (FR-30-09, -10). The domain stays free of localisation; these functions
// are its only bridge to the ARB strings.

import 'package:flutter/material.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/domain/references/formats.dart';
import 'package:phishguard/domain/references/reference.dart';
import 'package:phishguard/domain/references/verification.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The organisation's name.
String organisationName(AppLocalizations l10n, OrganisationId id) =>
    switch (id) {
      OrganisationId.israelPost => l10n.refOrgIsraelPost,
      OrganisationId.israelPolice => l10n.refOrgIsraelPolice,
    };

/// The kind's name.
String kindName(AppLocalizations l10n, ReferenceKind kind) => switch (kind) {
      ReferenceKind.postalItem => l10n.refKindPostal,
      ReferenceKind.trafficFine => l10n.refKindFine,
    };

/// What found the number.
String cueText(AppLocalizations l10n, ExtractionCue cue) => switch (cue) {
      ExtractionCue.s10Shape => l10n.refCueS10,
      ExtractionCue.postalContext => l10n.refCuePostal,
      ExtractionCue.fineContext => l10n.refCueFine,
    };

/// The format result in words. The standard's id is isolated so it keeps its
/// order inside a right-to-left sentence.
String formatText(AppLocalizations l10n, FormatResult result) =>
    switch (result) {
      FormatMatches(:final standard) =>
        l10n.refFormatMatches(bidiIsolateHost(standard.id)),
      FormatMismatch(:final standard) =>
        l10n.refFormatMismatch(bidiIsolateHost(standard.id)),
      NoDocumentedFormat() => l10n.refFormatNone,
    };

/// The format result's icon (always next to its words).
IconData formatIcon(FormatResult result) => switch (result) {
      FormatMatches() => Icons.rule,
      FormatMismatch() => Icons.error_outline,
      NoDocumentedFormat() => Icons.help_outline,
    };

/// A record's status in words.
String recordStatusText(AppLocalizations l10n, RecordStatus status) =>
    switch (status) {
      RecordStatus.postalInTransit => l10n.refStatusPostalInTransit,
      RecordStatus.postalAwaitingCollection =>
        l10n.refStatusPostalAwaitingCollection,
      RecordStatus.postalDelivered => l10n.refStatusPostalDelivered,
      RecordStatus.fineOutstanding => l10n.refStatusFineOutstanding,
      RecordStatus.fineSettled => l10n.refStatusFineSettled,
    };

/// Whether an outcome must be shown as synthetic: the verifier **or** the
/// record says so. A synthetic outcome is never worded as verified
/// (FR-30-09; contract invariant 2).
bool isSyntheticOutcome(VerificationOutcome outcome, ReferenceVerifier v) =>
    v.isSynthetic ||
    switch (outcome) {
      RecordFound(:final record) =>
        record.provenance == RecordProvenance.synthetic,
      NoRecord(:final provenance) => provenance == RecordProvenance.synthetic,
      _ => false,
    };

/// The verification state in words: state 3, 4 or 5 (FR-30-09).
String outcomeText(
  AppLocalizations l10n,
  VerificationOutcome outcome,
  OrganisationId organisation, {
  required bool synthetic,
}) {
  final org = organisationName(l10n, organisation);
  return switch (outcome) {
    NotChecked() => l10n.refStateNotChecked(org),
    VerificationUnavailable(:final reason) => switch (reason) {
        UnavailableReason.noAuthorisedIntegration =>
          l10n.refStateNoIntegration(org),
        UnavailableReason.serviceUnavailable =>
          l10n.refStateServiceUnavailable,
      },
    NoRecord() =>
      synthetic ? l10n.refStateNoRecordSynthetic : l10n.refStateNoRecord(org),
    RecordFound() => synthetic
        ? l10n.refStateRecordSynthetic
        : l10n.refStateRecordVerified(org),
  };
}

/// The verification state's icon (always next to its words).
IconData outcomeIcon(VerificationOutcome outcome, {required bool synthetic}) =>
    switch (outcome) {
      NotChecked() => Icons.radio_button_unchecked,
      VerificationUnavailable() => Icons.cloud_off_outlined,
      NoRecord() => Icons.search_off,
      RecordFound() =>
        synthetic ? Icons.science_outlined : Icons.verified_outlined,
    };
