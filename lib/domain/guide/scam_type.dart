/// FR-33 (PRD Amendment 009): one entry of the scam types guide.
library;

import 'package:phishguard/domain/learn/localized_text.dart';

/// A common kind of scam, described for the user.
class ScamType {
  /// Creates a scam type.
  const ScamType({
    required this.id,
    required this.title,
    required this.summary,
    required this.example,
    required this.signs,
    required this.steps,
  });

  /// A stable identifier, used in the route (`/guide/<id>`).
  final String id;

  /// The type's name.
  final LocalizedText title;

  /// One line on how it works.
  final LocalizedText summary;

  /// An invented example message.
  final LocalizedText example;

  /// The warning signs.
  final List<LocalizedText> signs;

  /// What to do.
  final List<LocalizedText> steps;
}
