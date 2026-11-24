/// Maps a server evidence code to its Hebrew explanation (FR-24).
///
/// WHY THE SERVER DOES NOT SEND THE PROSE
/// --------------------------------------
/// The engine's own `basis` field is developer-facing English. Sending it would
/// either put English into a Hebrew-first UI (Constitution V) or tempt a screen
/// into rendering an unlocalised string. So the server sends only the `code`
/// and this file turns it into words — which also means every user-facing
/// sentence about a finding is reviewable in the ARB files, in one place,
/// rather than scattered across server constants.
///
/// THE FALLBACK IS THE POINT
/// -------------------------
/// A code this build does not recognise must still produce a row. Dropping it
/// would make an older client look *more* reassuring than a newer one — the
/// user would see fewer findings and no hint that anything was missing. So an
/// unknown code renders a Hebrew sentence naming the raw code and telling the
/// user to update. `test/unit/evidence_strings_test.dart` asserts that every
/// code in the enum resolves, and that an unknown one falls back rather than
/// throwing.
library;

import 'package:phishguard/domain/urlcheck/url_check_result.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// Returns the Hebrew explanation for [finding].
///
/// Never throws and never returns an empty string: a finding always produces
/// something the user can read.
String evidenceText(AppLocalizations l10n, UrlFindingItem finding) {
  return switch (finding.code) {
    // --- limitations -------------------------------------------------------
    UrlEvidenceCode.urlParseFailed => l10n.evidenceUrlParseFailed,
    UrlEvidenceCode.unsupportedScheme => l10n.evidenceUnsupportedScheme,
    UrlEvidenceCode.publicSuffixUnknown => l10n.evidencePublicSuffixUnknown,
    UrlEvidenceCode.destinationNotVisible => l10n.evidenceDestinationNotVisible,
    UrlEvidenceCode.tooManyUrls => l10n.evidenceTooManyUrls,
    UrlEvidenceCode.brandRegistryCoverage => l10n.evidenceBrandRegistryCoverage,
    UrlEvidenceCode.brandRegistryStale => l10n.evidenceBrandRegistryStale,
    // --- observations ------------------------------------------------------
    UrlEvidenceCode.punycodeHost => l10n.evidencePunycodeHost,
    UrlEvidenceCode.idnHost => l10n.evidenceIdnHost,
    UrlEvidenceCode.shortenedLink => l10n.evidenceShortenedLink,
    UrlEvidenceCode.insecureScheme => l10n.evidenceInsecureScheme,
    UrlEvidenceCode.nonDefaultPort => l10n.evidenceNonDefaultPort,
    UrlEvidenceCode.subdomainDepth => l10n.evidenceSubdomainDepth,
    UrlEvidenceCode.hostlikeStringInPath => l10n.evidenceHostlikeStringInPath,
    // --- suspicious indicators --------------------------------------------
    UrlEvidenceCode.bidiControlInUrl => l10n.evidenceBidiControlInUrl,
    UrlEvidenceCode.userinfoPresent => l10n.evidenceUserinfoPresent,
    UrlEvidenceCode.userinfoHostlike => l10n.evidenceUserinfoHostlike,
    UrlEvidenceCode.rawIpHost => l10n.evidenceRawIpHost,
    UrlEvidenceCode.mixedScriptLabel => l10n.evidenceMixedScriptLabel,
    UrlEvidenceCode.embeddedDomainInSubdomain =>
      l10n.evidenceEmbeddedDomainInSubdomain,
    // --- brand registry ----------------------------------------------------
    UrlEvidenceCode.brandDomainAttribution =>
      l10n.evidenceBrandDomainAttribution,
    UrlEvidenceCode.brandConfusableHost => l10n.evidenceBrandConfusableHost,
    UrlEvidenceCode.brandLabelOtherSuffix => l10n.evidenceBrandLabelOtherSuffix,
    UrlEvidenceCode.brandResemblanceKnownInfrastructure =>
      l10n.evidenceBrandResemblanceKnownInfrastructure,
    // --- Israeli zone policy ------------------------------------------------
    UrlEvidenceCode.ilRestrictedZone => l10n.evidenceIlRestrictedZone,
    UrlEvidenceCode.invalidHebrewIlLabel => l10n.evidenceInvalidHebrewIlLabel,
    // --- absence ------------------------------------------------------------
    UrlEvidenceCode.noEvidenceFound => l10n.evidenceNoEvidenceFound,
    // --- a code from a newer server ----------------------------------------
    UrlEvidenceCode.unrecognised =>
      l10n.linkResultUnknownFinding(finding.rawCode),
  };
}
