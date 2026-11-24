// The vocabulary the URL engine speaks: what it found, how it knows, and from
// which version of which source.
//
// WHY THIS SHAPE
// --------------
// The engine exists so that a claim about a URL can be traced to something
// other than a language model's opinion. Three rules follow from that and are
// enforced by the types here rather than by convention:
//
//  1. **A kind is not a verdict.** `observation` and `limitation` carry no
//     judgement at all. A shortened link, a punycode host, an unfamiliar
//     domain or a random-looking identifier are facts about a string, not
//     evidence of fraud, and they are typed as such so that no downstream
//     consumer can accidentally sum them into a risk level.
//  2. **Nothing here claims safety.** There is no `benign` kind. The strongest
//     positive statement the model allows is `attribution` — "this registrable
//     domain is associated with this organisation, per a named source" — which
//     is a statement about *ownership*, not about whether the page is safe. M1
//     produces none; the kind exists so later work cannot quietly invent a
//     safety claim instead.
//  3. **Absence is explicit.** A URL that produced no suspicious indicator
//     gets an `unknown` / `no_evidence_found` item rather than an empty array,
//     because an empty array reads as "clean" to the next person who sees it.
//
// M1 deliberately contains no risk scoring. Mapping evidence onto the four PRD
// risk levels needs a calibrated, tested rule set; until that exists, the
// engine reports what it saw and nothing else.

/// The version of the structural rule set itself, reported as `sourceVersion`
/// for evidence that comes from this module's own logic rather than from a
/// data file. Bump it whenever a rule's meaning changes, so a corpus result
/// recorded against an older version is not silently compared with a newer one.
export const STRUCTURAL_RULES_VERSION = 'structural-rules-1';

/// What a piece of evidence asserts.
///
/// The PRD-facing four categories map onto these as:
///   verified malicious → `verified_malicious`
///   suspicious         → `suspicious_indicator`
///   ownership verified → `attribution` (NOT a safety claim)
///   unknown            → `unknown`, plus `observation` / `limitation` for
///                        facts and gaps that are not findings either way.
export type EvidenceKind =
  /// An authoritative source states this URL is malicious. Nothing in M1 can
  /// produce this: no threat-intelligence feed is integrated, and a feed that
  /// is merely *silent* about a URL never produces it either.
  | 'verified_malicious'
  /// A deterministic structural property that is meaningfully abnormal for a
  /// link sent to a consumer. On its own it proves nothing.
  | 'suspicious_indicator'
  /// An evidence-backed ownership association from a named registry.
  /// Reserved for a later milestone. States who a domain belongs to — never
  /// that a URL or the page behind it is safe.
  | 'attribution'
  /// A neutral, checkable fact about the URL's structure.
  | 'observation'
  /// Something the engine could not determine, stated plainly so the gap is
  /// visible instead of being read as a clean result.
  | 'limitation'
  /// No evidence either way.
  | 'unknown';

/// Where a piece of evidence came from. Every source is offline in M1.
export type EvidenceSource =
  /// The WHATWG URL parser (canonicalisation, IDNA, userinfo, host form).
  | 'whatwg_url'
  /// The vendored Public Suffix List.
  | 'public_suffix_list'
  /// Unicode script membership of the host's labels.
  | 'unicode_script'
  /// The vendored link-shortener list.
  | 'shortener_list'
  /// This module's own structural rules.
  | 'structural_rules';

/// Stable evidence codes. Each one is a claim the engine can defend.
export type EvidenceCode =
  // --- limitations -------------------------------------------------------
  /// The candidate looked like a URL but no parser would accept it. Reported
  /// rather than dropped: a URL an attacker crafted to break parsers is a
  /// result, not a non-event.
  | 'url_parse_failed'
  /// A scheme other than http/https. Not analysed, not discarded.
  | 'unsupported_scheme'
  /// The host's suffix is not in the Public Suffix List, so the registrable
  /// domain cannot be determined.
  | 'public_suffix_unknown'
  /// The link is shortened, so where it actually leads cannot be seen without
  /// following it, which this engine never does.
  | 'destination_not_visible'
  /// More URLs than the engine will examine in one message.
  | 'too_many_urls'
  // --- observations ------------------------------------------------------
  /// The host contains at least one punycode (`xn--`) label. A fact about
  /// encoding. Many legitimate internationalised domains are punycode.
  | 'punycode_host'
  /// The host is an internationalised (non-ASCII) name in the source text.
  | 'idn_host'
  /// The link is to a known shortening service.
  | 'shortened_link'
  /// Plain http rather than https.
  | 'insecure_scheme'
  /// An explicit, non-default port.
  | 'non_default_port'
  /// How many subdomain labels sit left of the registrable domain. Depth
  /// alone means nothing; it is recorded for later calibrated rules.
  | 'subdomain_depth'
  /// Something shaped like a hostname appears in the URL's path.
  | 'hostlike_string_in_path'
  // --- suspicious indicators --------------------------------------------
  /// Bidirectional control characters inside the URL. These exist to reorder
  /// displayed text and have no legitimate use in a link sent to a user.
  | 'bidi_control_in_url'
  /// The URL carries userinfo (`user:pass@host`). The displayed prefix is not
  /// the host the browser will contact, which is the whole point of the trick.
  | 'userinfo_present'
  /// Userinfo that itself contains a hostname-shaped string — the classic
  /// `https://real.bank.co.il@attacker.example/` form.
  | 'userinfo_hostlike'
  /// The host is a literal IP address rather than a name.
  | 'raw_ip_host'
  /// A single label mixes writing systems (e.g. Latin with Cyrillic), the
  /// structural signature of a homograph. A label written wholly in one
  /// script — Hebrew, Arabic, Latin — is normal and is not flagged.
  | 'mixed_script_label'
  /// A complete domain name is embedded in the subdomain, so the name the
  /// reader recognises is not the name that was registered —
  /// `bank.co.il.evil.ru` belongs to whoever registered `evil.ru`. Decided
  /// purely from the Public Suffix List: it needs no list of brands.
  ///
  /// KNOWN BENIGN CAUSE: the same shape is produced by CDNs, reverse proxies
  /// and hosting platforms — `www.example.com.cdn.provider.net`,
  /// `shop.example.co.il.pages.dev`. Those are ordinary infrastructure, not
  /// deception, and the finding's `basis` says so. It is an indicator, which
  /// means "worth looking at"; it is not a verdict, and M1 derives no verdict
  /// from any indicator.
  | 'embedded_domain_in_subdomain'
  // --- absence -----------------------------------------------------------
  /// The engine found nothing suspicious. Explicitly not a statement that the
  /// URL is safe.
  | 'no_evidence_found';

/// One checkable statement about one URL.
export interface UrlEvidence {
  /// What this asserts.
  readonly kind: EvidenceKind;
  /// Which statement it is.
  readonly code: EvidenceCode;
  /// Which source produced it.
  readonly source: EvidenceSource;
  /// The version of that source, so a finding stays traceable after the data
  /// is updated.
  readonly sourceVersion: string;
  /// Developer-facing explanation of why the code fired.
  ///
  /// PRIVACY: this string may name the host, which the report already shows,
  /// but it MUST NOT contain the path, query or fragment — those carry
  /// one-time codes, session tokens and identifiers (NFR-06, NFR-07).
  /// `test/url/privacy.test.ts` enforces this across the whole corpus.
  readonly basis: string;
}

/// Builds a [UrlEvidence] from this module's own structural rules.
export function structural(
  kind: EvidenceKind,
  code: EvidenceCode,
  basis: string,
): UrlEvidence {
  return {
    kind,
    code,
    source: 'structural_rules',
    sourceVersion: STRUCTURAL_RULES_VERSION,
    basis,
  };
}
