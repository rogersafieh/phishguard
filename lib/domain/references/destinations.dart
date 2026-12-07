// Feature 009, T906: official destinations, from the app's own list only
// (FR-30-15; research R4). Never derived from a message.

/// How a destination was identified.
final class IdentificationRecord {
  /// Creates a record.
  const IdentificationRecord({
    required this.sources,
    required this.identifiedOn,
    required this.openedByProject,
    required this.reverifyBy,
    this.method = 'independent sources, not from a message',
  });

  /// What identified the address, and where.
  final List<String> sources;

  /// When it was identified.
  final DateTime identifiedOn;

  /// How it was identified.
  final String method;

  /// Whether the project itself opened the page. False when the site refused
  /// automated reading; G-009-R then requires the owner to open it by hand.
  final bool openedByProject;

  /// The date by which it must be re-checked. A test fails after it.
  final DateTime reverifyBy;
}

/// An organisation's official page, from the app's own list.
final class OfficialDestination {
  /// Creates a destination.
  const OfficialDestination({
    required this.id,
    required this.url,
    required this.domain,
    required this.identification,
  });

  /// The id the official-site channel takes. The platform side resolves it
  /// against its own list; no address is ever passed.
  final String id;

  /// The address: https, with no query or fragment.
  final String url;

  /// The registrable domain, used to compare the message's own link hosts.
  final String domain;

  /// How it was identified.
  final IdentificationRecord identification;

  /// The address's host.
  String get host => Uri.parse(url).host;

  /// Whether [messageHost] is on this destination's domain. A match is not a
  /// sign that a message is genuine.
  bool sameDomainAs(String messageHost) {
    final h = messageHost.toLowerCase();
    return h == domain || h.endsWith('.$domain');
  }
}
