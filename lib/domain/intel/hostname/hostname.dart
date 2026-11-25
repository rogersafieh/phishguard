/// On-device hostname extraction for FR-25 (Feature 005, D10, D11).
///
/// Turns ONE link into the ONE value FR-25 may transmit: its complete,
/// canonical hostname. Nothing else from the link (path, query, fragment,
/// userinfo, port) and nothing from the message can leave the device on this
/// path, because the request accepts only a `Hostname`, and only
/// `normaliseLink` can create one.
///
/// THE CONTRACT
/// ------------
/// `specs/005-threat-intelligence/contracts/hostname-vectors.v2.json`. Every
/// client vector is asserted against the real ada parser on the Android
/// emulator (`integration_test/intel_hostname_vectors_test.dart`), and the
/// rules below against a fake parser on the host.
///
/// THIS FILE IMPLEMENTS NO URL OR IDNA LOGIC
/// -----------------------------------------
/// It decides the scheme, asks the WHATWG parser for the host, and applies
/// the contract's length and trailing-dot rules. Everything else (IDNA
/// mapping, Punycode, percent-decoding, IPv4 forms, authority boundaries) is
/// the parser's job.
library;

import 'package:phishguard/domain/intel/hostname/whatwg_host_parser.dart';

/// The longest hostname the contract accepts.
const int maxHostnameLength = 253;

/// The longest label the contract accepts.
const int maxLabelLength = 63;

/// A complete, canonical hostname, safe to transmit to FR-25.
///
/// Only [normaliseLink] can construct one, so a raw string, a URL or message
/// text cannot reach the FR-25 request by mistake.
final class Hostname {
  const Hostname._(this.value);

  /// The exact value shown to the user and transmitted: lowercase, IDNA
  /// A-labels, no trailing dot, all subdomains kept.
  final String value;

  /// Whether any label is an IDNA A-label, i.e. the name contains characters
  /// that are not Latin letters (the consent then shows the original form).
  bool get isInternationalised =>
      value.split('.').any((label) => label.startsWith('xn--'));

  /// Redacted, so a log line, assertion message or crash report that
  /// interpolates a `Hostname` can't leak a user-derived value (FR-25.10).
  /// Use [value] deliberately where the hostname itself is needed.
  @override
  String toString() => 'Hostname(<redacted>)';
}

/// The result of normalising one link. Only [HostnameFound] can be sent.
sealed class HostnameResult {
  const HostnameResult();
}

/// A hostname that may be checked, after consent.
final class HostnameFound extends HostnameResult {
  /// Wraps the found hostname.
  const HostnameFound(this.hostname);

  /// The hostname.
  final Hostname hostname;
}

/// The link could not be parsed into a hostname. Nothing is sent.
final class HostnameMalformed extends HostnameResult {
  /// The singleton result.
  const HostnameMalformed();
}

/// The link's scheme is not http or https. Nothing is sent.
final class HostnameUnsupportedScheme extends HostnameResult {
  /// The singleton result.
  const HostnameUnsupportedScheme();
}

/// The link points at an IP address, not a name. Nothing is sent.
final class HostnameIpLiteral extends HostnameResult {
  /// The singleton result.
  const HostnameIpLiteral();
}

/// The reference parser cannot run on this device, so the hostname cannot be
/// normalised reliably. Rejected explicitly; nothing is sent.
final class HostnameNotProcessable extends HostnameResult {
  /// The singleton result.
  const HostnameNotProcessable();
}

// WHATWG strips leading and trailing C0 controls and spaces before parsing.
final RegExp _surroundingC0 = RegExp(r'^[\u0000- ]+|[\u0000- ]+$');
final RegExp _schemePrefix = RegExp(r'^([a-zA-Z][a-zA-Z0-9+.\-]*):');
final RegExp _httpScheme = RegExp(r'^https?$', caseSensitive: false);
final RegExp _canonicalIpv4 = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$');

/// Normalises one extracted link per the contract's client rules.
///
/// [parser] is null when the reference parser is unavailable on this device.
HostnameResult normaliseLink(String input, WhatwgHostParser? parser) {
  final raw = input.replaceAll(_surroundingC0, '');

  // A leading `scheme:` counts as a scheme when `//` follows or the scheme
  // has no dot — so `bank.co.il:443/x` is a host with a port.
  final match = _schemePrefix.firstMatch(raw);
  final scheme = match?.group(1);
  final hasScheme =
      match != null &&
      (raw.substring(match.end).startsWith('//') || !scheme!.contains('.'));
  if (hasScheme && !_httpScheme.hasMatch(scheme!)) {
    return const HostnameUnsupportedScheme();
  }
  if (parser == null) return const HostnameNotProcessable();

  final parsed = parser.parse(hasScheme ? raw : 'https://$raw');
  if (parsed == null) return const HostnameMalformed();

  var host = parsed.hostname;
  if (host.isEmpty) return const HostnameMalformed();
  if (parsed.type != WhatwgHostType.domain ||
      host.startsWith('[') ||
      _canonicalIpv4.hasMatch(host)) {
    return const HostnameIpLiteral();
  }
  if (host.endsWith('.')) host = host.substring(0, host.length - 1);
  if (host.isEmpty || host.endsWith('.')) return const HostnameMalformed();
  if (host.length > maxHostnameLength) return const HostnameMalformed();
  if (host.split('.').any((l) => l.isEmpty || l.length > maxLabelLength)) {
    return const HostnameMalformed();
  }
  return HostnameFound(Hostname._(host));
}
