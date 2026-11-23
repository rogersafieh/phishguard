/// Remembers that the current session text arrived from another app (FR-23).
///
/// Drives the provenance notice on S02 (AC-09). The user needs to know *why*
/// text they did not type is sitting in the field, and that it still has to
/// pass the upload confirmation like anything else.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/data/sharing/shared_text_channel.dart';

/// Holds the origin of the session text, or `null` when the user typed or
/// pasted it themselves.
class SharedTextOrigin extends Notifier<SharedTextSource?> {
  @override
  SharedTextSource? build() => null;

  /// Where the session text came from, or `null` if the user entered it.
  SharedTextSource? get origin => state;

  /// Records that the text came in from [source].
  set origin(SharedTextSource? source) => state = source;

  /// Forgets the origin, once the notice has served its purpose.
  void clear() => state = null;
}

/// Provides the origin of the session text.
final sharedTextOriginProvider =
    NotifierProvider<SharedTextOrigin, SharedTextSource?>(
  SharedTextOrigin.new,
);
