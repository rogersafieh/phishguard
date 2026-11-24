/// The result of an AI-free structural link check (FR-24).
///
/// Deliberately NOT a `RiskReport`: there is no risk level here, and there
/// never will be from this flow until a calibrated mapping exists and a PRD
/// amendment authorises it (Constitution IV, "No level is also an answer").
/// Keeping the two types separate is what stops a findings list drifting into
/// something the UI can render as a verdict.
///
/// Everything here is a *classified statement about a string*. The engine that
/// produced it performed no network request of any kind: no fetch, no DNS, no
/// redirect expansion, no reputation lookup.
library;

/// What a finding asserts. Mirrors the server's `EvidenceKind`.
///
/// The order of the values is the order the result screen presents them, which
/// is deliberate: what needs attention first, then what is merely true, then
/// what could not be determined.
enum UrlEvidenceKind {
  /// An authoritative source states the URL is malicious. Nothing in the
  /// current engine can produce this — no threat feed is integrated — but the
  /// kind exists so a future one cannot be quietly folded into a weaker kind.
  verifiedMalicious,

  /// A deterministic structural property that is meaningfully abnormal. On its
  /// own it proves nothing, and the UI must not present it as a conclusion.
  suspiciousIndicator,

  /// An evidence-backed ownership association from the brand registry. States
  /// *whose domain this is* — never that the URL is safe.
  attribution,

  /// A neutral, checkable fact about the URL's structure. Not a finding.
  observation,

  /// Something the check could not determine, stated so the gap is visible
  /// rather than read as a clean result.
  limitation,

  /// No evidence either way.
  unknown,

  /// A kind this build does not recognise, because the server is newer.
  ///
  /// Treated as [unknown] for presentation, never dropped: a finding we cannot
  /// classify is still a finding, and silently discarding it would make an
  /// older client look more reassuring than a newer one.
  unrecognised,
}

/// Which statement a finding makes. Mirrors the server's `EvidenceCode`.
///
/// Each value has a Hebrew string in the ARB files, enforced by a test over
/// this whole enum.
enum UrlEvidenceCode {
  // --- limitations ---------------------------------------------------------
  /// Looked like a URL, but no parser accepted it.
  urlParseFailed,

  /// A scheme other than http/https; not analysed, not discarded.
  unsupportedScheme,

  /// The suffix is not in the Public Suffix List, so no registrable domain.
  publicSuffixUnknown,

  /// A shortened link: where it leads cannot be seen without following it.
  destinationNotVisible,

  /// More URLs than the engine examines in one submission.
  tooManyUrls,

  /// No brand in the registry matched this host. Emitted on every host.
  brandRegistryCoverage,

  /// The matching registry record is past its review-due date.
  brandRegistryStale,

  // --- observations --------------------------------------------------------
  /// The host contains at least one punycode (`xn--`) label.
  punycodeHost,

  /// The host is an internationalised (non-ASCII) name as written.
  idnHost,

  /// The link points at a known shortening service.
  shortenedLink,

  /// Plain http rather than https.
  insecureScheme,

  /// An explicit, non-default port.
  nonDefaultPort,

  /// How many subdomain labels sit left of the registrable domain.
  subdomainDepth,

  /// Something shaped like a hostname appears in the URL's path.
  hostlikeStringInPath,

  // --- suspicious indicators ----------------------------------------------
  /// Bidirectional control characters inside the URL.
  bidiControlInUrl,

  /// The URL carries `user:pass@host`, so the visible prefix is not the host.
  userinfoPresent,

  /// Userinfo that itself contains a hostname-shaped string.
  userinfoHostlike,

  /// The host is a literal IP address rather than a name.
  rawIpHost,

  /// A single label mixes writing systems — the homograph signature.
  mixedScriptLabel,

  /// A whole domain is embedded in the subdomain, so the recognisable name is
  /// not the registered one.
  embeddedDomainInSubdomain,

  // --- brand registry -----------------------------------------------------
  /// This domain was published as an organisation's, per named sources.
  brandDomainAttribution,

  /// The name is visually indistinguishable from a brand's, on a domain that
  /// is not that brand's.
  brandConfusableHost,

  /// The name matches a brand's exactly but under a different public suffix.
  brandLabelOtherSuffix,

  /// Resembles a brand, but the domain is known legitimate infrastructure.
  brandResemblanceKnownInfrastructure,

  // --- Israeli zone policy -------------------------------------------------
  /// The host sits in an Israeli zone only a named class of body may register.
  ilRestrictedZone,

  /// A Hebrew label using characters the `.il` rules forbid.
  invalidHebrewIlLabel,

  // --- absence -------------------------------------------------------------
  /// Nothing suspicious was found. Explicitly not a statement of safety.
  noEvidenceFound,

  /// A code this build does not know, because the server is newer.
  ///
  /// The raw wire value is kept on the finding so the screen can still name
  /// it. This is the forward-compatibility hinge: adding a code server-side
  /// must degrade one row, never break the whole response.
  unrecognised,
}

/// One classified statement about one URL.
class UrlFindingItem {
  /// Creates a [UrlFindingItem].
  const UrlFindingItem({
    required this.kind,
    required this.code,
    required this.source,
    required this.sourceVersion,
    required this.rawCode,
  });

  /// What this finding asserts.
  final UrlEvidenceKind kind;

  /// Which statement it is, or [UrlEvidenceCode.unrecognised].
  final UrlEvidenceCode code;

  /// Which source produced it (e.g. `public_suffix_list`), as sent.
  final String source;

  /// The version of that source, so a finding stays traceable.
  final String sourceVersion;

  /// The code exactly as the server sent it.
  ///
  /// Kept even when [code] resolved, so an unrecognised code can be shown by
  /// name and a bug report can quote what actually arrived.
  final String rawCode;

  /// Whether this build understood the code it was given.
  bool get isRecognised => code != UrlEvidenceCode.unrecognised;
}

/// What the check concluded about one URL found in the submitted text.
class CheckedUrl {
  /// Creates a [CheckedUrl].
  const CheckedUrl({
    required this.index,
    required this.host,
    required this.registrableDomain,
    required this.publicSuffix,
    required this.scheme,
    required this.hadExplicitScheme,
    required this.findings,
  });

  /// Position among the URLs found, in discovery order.
  final int index;

  /// Canonical host (punycode for an internationalised name), or null when
  /// the candidate did not parse.
  final String? host;

  /// Public suffix plus one label — *the domain that was actually registered*.
  ///
  /// This is the single most useful fact the check produces: for
  /// `bankleumi.co.il.evil.ru` the answer to "whose site is this?" is
  /// `evil.ru`. The result screen shows it first for that reason.
  final String? registrableDomain;

  /// The public suffix alone, or null.
  final String? publicSuffix;

  /// `http`, `https`, the rejected scheme, or null if none was found.
  final String? scheme;

  /// False when the engine had to assume `https://`.
  final bool hadExplicitScheme;

  /// Every finding about this URL, never empty: the engine emits an explicit
  /// absence item rather than nothing, so silence cannot read as "clean".
  final List<UrlFindingItem> findings;

  /// Findings of one kind, in the order received.
  List<UrlFindingItem> ofKind(UrlEvidenceKind kind) =>
      findings.where((item) => item.kind == kind).toList();

  /// Findings that need the user's attention: indicators and anything a
  /// future threat feed would mark malicious.
  List<UrlFindingItem> get attentionFindings => findings
      .where(
        (item) =>
            item.kind == UrlEvidenceKind.suspiciousIndicator ||
            item.kind == UrlEvidenceKind.verifiedMalicious,
      )
      .toList();

  /// Findings that state a gap rather than a fact: limitations, unknowns, and
  /// anything this build could not classify.
  List<UrlFindingItem> get gapFindings => findings
      .where(
        (item) =>
            item.kind == UrlEvidenceKind.limitation ||
            item.kind == UrlEvidenceKind.unknown ||
            item.kind == UrlEvidenceKind.unrecognised,
      )
      .toList();
}

/// The whole result of one link check.
///
/// Note the absence of a `riskLevel` field. That is the type doing its job.
class UrlCheckResult {
  /// Creates a [UrlCheckResult].
  const UrlCheckResult({
    required this.requestId,
    required this.urls,
    required this.messageFindings,
    required this.engineVersion,
    required this.policyVersion,
    required this.checkedAt,
  });

  /// The request this answers.
  final String requestId;

  /// One entry per URL found. Empty when the text held no usable URL — a
  /// complete answer, not a failure.
  final List<CheckedUrl> urls;

  /// Findings about the submitted text as a whole rather than any one URL.
  final List<UrlFindingItem> messageFindings;

  /// Which version of the rule set produced this.
  final String engineVersion;

  /// Which version of the output policy framed it.
  final String policyVersion;

  /// Server clock at the time of the check.
  final DateTime checkedAt;

  /// Whether the submitted text contained nothing the engine could check.
  bool get foundNoUrl => urls.isEmpty;
}
