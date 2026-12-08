/// The platform boundary for text the user shared into the app (FR-23).
///
/// Receiving shared text needs no Android permission: the user picks the text
/// and picks this app. Nothing here reads messages, notifications or the
/// clipboard, and nothing here transmits — an intake's only destination is the
/// editable input field (Constitution II).
///
/// The interface exists so the routing rules can be widget-tested with a fake,
/// without an emulator and without a `MethodChannel`.
///
/// Feature 011 (PRD Amendment 008): a screenshot shared into the app arrives
/// on the same channel, under the same once-only rule, as a
/// [SharedImageIntake]. Its only destination is the screenshot screen, where
/// nothing happens to it until the user asks for its text to be read on the
/// phone. The picture itself is never sent.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/data/ocr/screenshot_channel.dart';

/// The channel name shared with `MainActivity.kt`.
const String kSharedTextChannelName = 'phishguard/shared_text';

/// Which Android entry point handed the text over.
enum SharedTextSource {
  /// The system share sheet (`ACTION_SEND`).
  share,

  /// The text-selection action menu (`ACTION_PROCESS_TEXT`).
  processText,
}

/// Something handed to the app from outside, exactly once: text or a picture.
@immutable
sealed class SharedIntake {
  const SharedIntake();

  /// Monotonic id minted by the platform side.
  ///
  /// The cold-launch pull and the warm-launch push can both carry the same
  /// share, so the id is what makes handling it idempotent (FR-23.5).
  int get id;

  /// Where it came from.
  SharedTextSource get source;

  /// Decodes a platform payload, or returns `null` when it is not usable.
  static SharedIntake? tryDecode(Object? payload) {
    if (payload is Map && payload.containsKey('image')) {
      return SharedImageIntake.tryDecode(payload);
    }
    return SharedTextIntake.tryDecode(payload);
  }
}

/// One text handed to the app from outside, exactly once.
class SharedTextIntake extends SharedIntake {
  /// Creates a [SharedTextIntake].
  const SharedTextIntake({
    required this.id,
    required this.text,
    required this.source,
  });

  @override
  final int id;

  /// The text the user shared. Never logged, never persisted.
  final String text;

  @override
  final SharedTextSource source;

  /// Decodes a platform payload, or returns `null` when it is not usable.
  ///
  /// Defensive by design: this is the one place untyped platform data enters
  /// the app, and a malformed payload must not throw on the UI thread. Blank
  /// text is rejected here too, so a whitespace-only share can never clear the
  /// user's draft (FR-23.7).
  static SharedTextIntake? tryDecode(Object? payload) {
    if (payload is! Map) {
      return null;
    }
    final Object? id = payload['id'];
    final Object? text = payload['text'];
    if (id is! int || text is! String || text.trim().isEmpty) {
      return null;
    }
    return SharedTextIntake(
      id: id,
      text: text,
      source: payload['source'] == 'processText'
          ? SharedTextSource.processText
          : SharedTextSource.share,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SharedTextIntake &&
      other.id == id &&
      other.text == text &&
      other.source == source;

  @override
  int get hashCode => Object.hash(id, text, source);

  /// Deliberately omits [text]: an intake holds a suspicious message, and a
  /// default `toString` would leak it into any log line or error report that
  /// interpolates the object (NFR-07).
  @override
  String toString() => 'SharedTextIntake(id: $id, source: $source)';
}

/// One screenshot shared into the app (Feature 011): the picture, in memory,
/// or the reason the platform side refused it.
class SharedImageIntake extends SharedIntake {
  /// Creates a [SharedImageIntake]; exactly one of [picture] and [refusal].
  const SharedImageIntake({required this.id, this.picture, this.refusal})
      : assert(
          (picture == null) != (refusal == null),
          'a picture or a refusal',
        );

  @override
  final int id;

  @override
  SharedTextSource get source => SharedTextSource.share;

  /// The picture, when it passed the platform's checks.
  final PickedPicture? picture;

  /// Why it was refused, otherwise.
  final ImageRefusal? refusal;

  /// Decodes `{id, source, image: {status, ...}}`, or returns `null`.
  static SharedImageIntake? tryDecode(Map<Object?, Object?> payload) {
    final id = payload['id'];
    if (id is! int) {
      return null;
    }
    return switch (PickOutcome.decode(payload['image'])) {
      PickedOutcome(:final picture) =>
        SharedImageIntake(id: id, picture: picture),
      PickRefused(:final reason) => SharedImageIntake(id: id, refusal: reason),
      PickCancelled() =>
        SharedImageIntake(id: id, refusal: ImageRefusal.unreadable),
    };
  }

  /// Omits the picture (NFR-07).
  @override
  String toString() => 'SharedImageIntake(id: $id, refused: $refusal)';
}

/// Delivers text shared into the app.
abstract interface class SharedTextChannel {
  /// Takes the share the platform parked before Dart was listening, if any.
  ///
  /// Used once at startup for the cold-launch case. Returns `null` when the app
  /// was launched normally.
  Future<SharedIntake?> takePending();

  /// Shares that arrive while the app is already running.
  Stream<SharedIntake> get incoming;
}

/// The real [SharedTextChannel], backed by a [MethodChannel].
class PlatformSharedTextChannel implements SharedTextChannel {
  /// Creates a channel over [channel], defaulting to the app's own.
  PlatformSharedTextChannel({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(kSharedTextChannelName) {
    _channel.setMethodCallHandler(_onCall);
  }

  final MethodChannel _channel;
  final StreamController<SharedIntake> _incoming =
      StreamController<SharedIntake>.broadcast();

  @override
  Stream<SharedIntake> get incoming => _incoming.stream;

  @override
  Future<SharedIntake?> takePending() async {
    try {
      final payload =
          await _channel.invokeMethod<Object?>('takePendingSharedText');
      return SharedIntake.tryDecode(payload);
    } on MissingPluginException {
      // No platform side (a test harness, or a non-Android target): there is
      // nothing to intake, which is not an error.
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<void> _onCall(MethodCall call) async {
    if (call.method != 'onSharedText') {
      return;
    }
    final intake = SharedIntake.tryDecode(call.arguments);
    if (intake != null && !_incoming.isClosed) {
      _incoming.add(intake);
    }
    // Returning normally acknowledges receipt; the platform side then drops its
    // parked copy. Throwing would leave it parked for the next pull instead.
  }

  /// Releases the stream and detaches the handler.
  Future<void> dispose() async {
    _channel.setMethodCallHandler(null);
    await _incoming.close();
  }
}

/// Provides the app's [SharedTextChannel].
///
/// Overridden with a fake in tests; the real one is created lazily, so a test
/// that never mounts the listener never touches a platform channel.
final sharedTextChannelProvider = Provider<SharedTextChannel>((ref) {
  final channel = PlatformSharedTextChannel();
  ref.onDispose(channel.dispose);
  return channel;
});
