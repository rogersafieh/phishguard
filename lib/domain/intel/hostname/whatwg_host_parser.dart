/// The parser FR-25's hostname normalisation depends on (Feature 005, D11).
///
/// The real implementation is ada, the same WHATWG URL engine the server
/// uses (`AdaHostParser` in `lib/data/intel/`). The domain layer depends only
/// on this interface, so its rules can be unit-tested on the host, where the
/// native library is not available.
library;

/// The kind of host the WHATWG parser found.
enum WhatwgHostType {
  /// A domain name (the parser's "default" host type).
  domain,

  /// An IPv4 address, in any of the forms WHATWG accepts.
  ipv4,

  /// A bracketed IPv6 address.
  ipv6,
}

/// The host of a successfully parsed URL.
final class WhatwgHost {
  /// Creates a parsed host.
  const WhatwgHost({required this.hostname, required this.type});

  /// The canonical host, as WHATWG serialises it (lowercase, IDNA A-labels).
  final String hostname;

  /// Whether the host is a domain or an IP literal.
  final WhatwgHostType type;
}

/// Parses an absolute URL per the WHATWG URL Standard.
abstract interface class WhatwgHostParser {
  /// Returns the URL's host, or null if the parser rejects the URL.
  WhatwgHost? parse(String absoluteUrl);
}
