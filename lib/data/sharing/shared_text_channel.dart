/// The platform boundary for text the user shared into the app (FR-23).
///
/// Receiving shared text needs no Android permission: the user picks the text
/// and picks this app. Nothing here reads messages, notifications or the
/// clipboard, and nothing here transmits — an intake's only destination is the
/// editable input field (Constitution II).
///
/// The interface exists so the routing rules can be widget-tested with a fake,
/// without an emulator and without a `MethodChannel`.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The channel name shared with `MainActivity.kt`.
const String kSharedTextChannelName = 'phishguard/shared_text';

/// Which Android entry point handed the text over.
enum SharedTextSource {
  /// The system share sheet (`ACTION_SEND`).
  share,

  /// The text-selection action menu (`ACTION_PROCESS_TEXT`).
  processText,
}

/// One text handed to the app from outside, exactly once.
@immutable
class SharedTextIntake {
  /// Creates a [SharedTextIntake].
  const SharedTextIntake({
    required this.id,
    required this.text,
    required this.source,
  });

  /// Monotonic id minted by the platform side.
  ///
  /// The cold-launch pull and the warm-launch push can both carry the same
  /// share, so the id is what makes handling it idempotent (FR-23.5).
  final int id;

  /// The text the user shared. Never logged, never persisted.
  final String text;

  /// Where it came from.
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

/// Delivers text shared into the app.
abstract interface class SharedTextChannel {
  /// Takes the share the platform parked before Dart was listening, if any.
  ///
  /// Used once at startup for the cold-launch case. Returns `null` when the app
  /// was launched normally.
  Future<SharedTextIntake?> takePending();

  /// Shares that arrive while the app is already running.
  Stream<SharedTextIntake> get incoming;
}

/// The real [SharedTextChannel], backed by a [MethodChannel].
class PlatformSharedTextChannel implements SharedTextChannel {
  /// Creates a channel over [channel], defaulting to the app's own.
  PlatformSharedTextChannel({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(kSharedTextChannelName) {
    _channel.setMethodCallHandler(_onCall);
  }

  final MethodChannel _channel;
  final StreamController<SharedTextIntake> _incoming =
      StreamController<SharedTextIntake>.broadcast();

  @override
  Stream<SharedTextIntake> get incoming => _incoming.stream;

  @override
  Future<SharedTextIntake?> takePending() async {
    try {
      final payload =
          await _channel.invokeMethod<Object?>('takePendingSharedText');
      return SharedTextIntake.tryDecode(payload);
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
    final intake = SharedTextIntake.tryDecode(call.arguments);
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
