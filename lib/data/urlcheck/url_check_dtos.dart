/// Wire → domain decoding for `POST /v1/check-url` (FR-24).
///
/// WHY THIS IS HAND-WRITTEN RATHER THAN GENERATED
/// ----------------------------------------------
/// The rest of the app uses `freezed` / `json_serializable`. Here the decoding
/// must be tolerant in one specific way that generated code gets wrong: a
/// `kind` or `code` this build does not recognise must degrade to a sentinel,
/// **not** throw.
///
/// A generated `fromJson` throws on an unknown enum value. That would turn one
/// new server-side finding into a whole-response parse failure, and the user
/// would see an error instead of the other findings — making an older client
/// look *more* reassuring than a newer one. That is the opposite of what a
/// safety tool should do when it is out of date, so the tolerance is written
/// by hand, kept small, and tested directly.
///
/// Everything else is strict. A missing required field, a wrong JSON type or a
/// malformed timestamp is a [SchemaInvalidError]: per NFR-12 a response that
/// does not match the contract is a failure, never a result.
library;

import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/domain/urlcheck/url_check_result.dart';

/// Wire values for [UrlEvidenceKind], exactly as the server sends them.
const Map<String, UrlEvidenceKind> _kindByWire = <String, UrlEvidenceKind>{
  'verified_malicious': UrlEvidenceKind.verifiedMalicious,
  'suspicious_indicator': UrlEvidenceKind.suspiciousIndicator,
  'attribution': UrlEvidenceKind.attribution,
  'observation': UrlEvidenceKind.observation,
  'limitation': UrlEvidenceKind.limitation,
  'unknown': UrlEvidenceKind.unknown,
};

/// Wire values for [UrlEvidenceCode], exactly as the server sends them.
///
/// Kept as an explicit table rather than derived from the enum names: the wire
/// format is a contract with the server, and deriving it from Dart identifiers
/// would let a rename silently change the protocol.
const Map<String, UrlEvidenceCode> _codeByWire = <String, UrlEvidenceCode>{
  'url_parse_failed': UrlEvidenceCode.urlParseFailed,
  'unsupported_scheme': UrlEvidenceCode.unsupportedScheme,
  'public_suffix_unknown': UrlEvidenceCode.publicSuffixUnknown,
  'destination_not_visible': UrlEvidenceCode.destinationNotVisible,
  'too_many_urls': UrlEvidenceCode.tooManyUrls,
  'brand_registry_coverage': UrlEvidenceCode.brandRegistryCoverage,
  'brand_registry_stale': UrlEvidenceCode.brandRegistryStale,
  'punycode_host': UrlEvidenceCode.punycodeHost,
  'idn_host': UrlEvidenceCode.idnHost,
  'shortened_link': UrlEvidenceCode.shortenedLink,
  'insecure_scheme': UrlEvidenceCode.insecureScheme,
  'non_default_port': UrlEvidenceCode.nonDefaultPort,
  'subdomain_depth': UrlEvidenceCode.subdomainDepth,
  'hostlike_string_in_path': UrlEvidenceCode.hostlikeStringInPath,
  'bidi_control_in_url': UrlEvidenceCode.bidiControlInUrl,
  'userinfo_present': UrlEvidenceCode.userinfoPresent,
  'userinfo_hostlike': UrlEvidenceCode.userinfoHostlike,
  'raw_ip_host': UrlEvidenceCode.rawIpHost,
  'mixed_script_label': UrlEvidenceCode.mixedScriptLabel,
  'embedded_domain_in_subdomain': UrlEvidenceCode.embeddedDomainInSubdomain,
  'brand_domain_attribution': UrlEvidenceCode.brandDomainAttribution,
  'brand_confusable_host': UrlEvidenceCode.brandConfusableHost,
  'brand_label_other_suffix': UrlEvidenceCode.brandLabelOtherSuffix,
  'brand_resemblance_known_infrastructure':
      UrlEvidenceCode.brandResemblanceKnownInfrastructure,
  'il_restricted_zone': UrlEvidenceCode.ilRestrictedZone,
  'invalid_hebrew_il_label': UrlEvidenceCode.invalidHebrewIlLabel,
  'no_evidence_found': UrlEvidenceCode.noEvidenceFound,
};

/// The wire name for a code, for tests and for asserting parity with the
/// server's `EvidenceCode` union.
String? wireNameOfCode(UrlEvidenceCode code) {
  for (final entry in _codeByWire.entries) {
    if (entry.value == code) {
      return entry.key;
    }
  }
  return null;
}

/// Decodes one finding. Never throws on an unknown `kind` or `code`.
UrlFindingItem findingFromJson(Map<String, dynamic> json) {
  final rawCode = _requireString(json, 'code');
  final rawKind = _requireString(json, 'kind');
  return UrlFindingItem(
    // An unrecognised kind becomes `unrecognised`, which the result screen
    // groups with the gaps — honest about not knowing, rather than guessing a
    // severity for a finding it cannot interpret.
    kind: _kindByWire[rawKind] ?? UrlEvidenceKind.unrecognised,
    code: _codeByWire[rawCode] ?? UrlEvidenceCode.unrecognised,
    source: _requireString(json, 'source'),
    sourceVersion: _requireString(json, 'sourceVersion'),
    rawCode: rawCode,
  );
}

/// Decodes one checked URL.
CheckedUrl checkedUrlFromJson(Map<String, dynamic> json) {
  final findings = _requireList(json, 'findings')
      .map((item) => findingFromJson(_asMap(item)))
      .toList();
  return CheckedUrl(
    index: _requireInt(json, 'index'),
    host: _optionalString(json, 'host'),
    registrableDomain: _optionalString(json, 'registrableDomain'),
    publicSuffix: _optionalString(json, 'publicSuffix'),
    scheme: _optionalString(json, 'scheme'),
    hadExplicitScheme: _requireBool(json, 'hadExplicitScheme'),
    findings: findings,
  );
}

/// Decodes the whole response, or throws [SchemaInvalidError].
///
/// Also rejects a response that carries a risk level. That is not paranoia
/// about our own server: it is the client half of Constitution IV. If a future
/// server build, a proxy, or a misconfigured deployment ever returned a
/// `riskLevel` on this endpoint, rendering it would be a verdict this check
/// never earned — so the response is refused instead.
UrlCheckResult urlCheckResultFromJson(Map<String, dynamic> json) {
  if (json.containsKey('riskLevel') || json.containsKey('score')) {
    throw const SchemaInvalidError();
  }

  final checkedAt = DateTime.tryParse(_requireString(json, 'checkedAt'));
  if (checkedAt == null) {
    throw const SchemaInvalidError();
  }

  return UrlCheckResult(
    requestId: _requireString(json, 'requestId'),
    urls: _requireList(json, 'urls')
        .map((item) => checkedUrlFromJson(_asMap(item)))
        .toList(),
    messageFindings: _requireList(json, 'messageFindings')
        .map((item) => findingFromJson(_asMap(item)))
        .toList(),
    engineVersion: _requireString(json, 'engineVersion'),
    policyVersion: _requireString(json, 'policyVersion'),
    checkedAt: checkedAt,
  );
}

// --- strict primitives -------------------------------------------------------
//
// Each throws SchemaInvalidError rather than a cast error, so a malformed
// response surfaces as the documented failure (NFR-12) instead of an
// unhandled TypeError. None of them includes the offending value in the
// thrown error: the value is part of a URL (NFR-07).

Map<String, dynamic> _asMap(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  throw const SchemaInvalidError();
}

List<Object?> _requireList(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is List) {
    return value;
  }
  throw const SchemaInvalidError();
}

String _requireString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.isNotEmpty) {
    return value;
  }
  throw const SchemaInvalidError();
}

String? _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  throw const SchemaInvalidError();
}

int _requireInt(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is int) {
    return value;
  }
  throw const SchemaInvalidError();
}

bool _requireBool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is bool) {
    return value;
  }
  throw const SchemaInvalidError();
}
