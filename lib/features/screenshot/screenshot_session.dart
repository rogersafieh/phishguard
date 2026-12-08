/// The screenshot being checked, held in memory only (FR-03, FR-05, PRD
/// Amendment 008; Constitution VI).
///
/// The picture lives in this notifier while the user is in the flow, and is
/// dropped, with its decoded copy in Flutter's image cache, when they leave it,
/// start a new check, or another share arrives. It is never written to a file,
/// never put in history and never sent: only the text the user approves on
/// the consent step can leave the phone.
///
/// Reading is started only by the user's tap ([ScreenshotSession.read]),
/// never by choosing or receiving a picture.
library;

import 'dart:async';

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/data/ocr/screenshot_channel.dart';
import 'package:phishguard/domain/ocr/ocr_reading.dart';

/// A picture held for the current check.
class ScreenshotPicture {
  /// Creates a [ScreenshotPicture] from [picture].
  ScreenshotPicture(this.picture) : image = MemoryImage(picture.bytes);

  /// The encoded picture and its size.
  final PickedPicture picture;

  /// The one image provider used to show it, so its cache entry can be evicted.
  final MemoryImage image;

  /// Drops the decoded copy from Flutter's image cache.
  void evict() => unawaited(image.evict());

  @override
  String toString() => 'ScreenshotPicture($picture)';
}

/// Why the screen shows a problem instead of text.
enum ScreenshotProblem {
  /// Over 10 MB or too many pixels.
  tooLarge,

  /// Not PNG or JPEG.
  unsupported,

  /// Not a decodable picture.
  damaged,

  /// Could not be read from its source.
  unreadable,

  /// No picker could be opened.
  noPicker,

  /// The reading found no text.
  noText,

  /// The reading took more than 30 seconds (NFR-02).
  timedOut,

  /// Reading is not available on this phone.
  engineUnavailable,

  /// The engine failed.
  failed;

  /// Whether trying the same picture again can help.
  bool get canRetry =>
      this == timedOut || this == failed || this == engineUnavailable;

  /// The problem for a refused picture.
  static ScreenshotProblem fromRefusal(ImageRefusal reason) => switch (reason) {
    ImageRefusal.tooLarge => tooLarge,
    ImageRefusal.unsupported => unsupported,
    ImageRefusal.damaged => damaged,
    ImageRefusal.unreadable => unreadable,
    ImageRefusal.noPicker => noPicker,
  };
}

/// Where the screenshot check stands.
sealed class ScreenshotState {
  const ScreenshotState();

  /// The picture, when there is one.
  ScreenshotPicture? get picture => null;
}

/// No picture yet.
class ScreenshotIdle extends ScreenshotState {
  /// Creates a [ScreenshotIdle].
  const ScreenshotIdle();
}

/// A picture is chosen and waits for the user to ask for its text.
class ScreenshotChosen extends ScreenshotState {
  /// Creates a [ScreenshotChosen].
  const ScreenshotChosen(this.picture);

  @override
  final ScreenshotPicture picture;
}

/// The text is being read on the phone.
class ScreenshotReading extends ScreenshotState {
  /// Creates a [ScreenshotReading].
  const ScreenshotReading(this.picture);

  @override
  final ScreenshotPicture picture;
}

/// Text was read and waits for the user's review.
class ScreenshotRead extends ScreenshotState {
  /// Creates a [ScreenshotRead].
  const ScreenshotRead(this.picture, this.reading, {this.handedOver = false});

  @override
  final ScreenshotPicture picture;

  /// What was read.
  final OcrReading reading;

  /// Whether the text was put in the input field (S02) for editing.
  final bool handedOver;
}

/// Something stopped the check; [picture] is kept when it can still be used.
class ScreenshotFailed extends ScreenshotState {
  /// Creates a [ScreenshotFailed].
  const ScreenshotFailed(this.problem, {this.picture});

  /// What went wrong.
  final ScreenshotProblem problem;

  @override
  final ScreenshotPicture? picture;
}

/// The languages to read, all three by default; the user can narrow them.
class OcrLanguages extends Notifier<Set<OcrLanguage>> {
  @override
  Set<OcrLanguage> build() => OcrLanguage.values.toSet();

  /// Turns [language] on or off; at least one always stays on.
  void toggle(OcrLanguage language) {
    final next = {...state};
    if (!next.remove(language)) {
      next.add(language);
    }
    if (next.isNotEmpty) {
      state = next;
    }
  }
}

/// Provides the languages to read.
final ocrLanguagesProvider = NotifierProvider<OcrLanguages, Set<OcrLanguage>>(
  OcrLanguages.new,
);

/// Owns the screenshot check.
class ScreenshotSession extends Notifier<ScreenshotState> {
  /// Bumped on every new picture or clear, so a reading that finishes late
  /// for a picture the user has moved on from is ignored.
  int _generation = 0;

  /// The picture currently held, kept apart from `state` because Riverpod
  /// forbids reading `state` while the provider is being disposed.
  ScreenshotPicture? _held;

  @override
  ScreenshotState build() {
    ref.onDispose(() => _held?.evict());
    return const ScreenshotIdle();
  }

  ScreenshotPlatform get _platform => ref.read(screenshotPlatformProvider);

  /// Opens the system picker. Choosing does not start reading.
  Future<void> pick() async {
    final generation = ++_generation;
    final outcome = await _platform.pick();
    if (generation != _generation) {
      return;
    }
    switch (outcome) {
      case PickedOutcome(:final picture):
        _replace(ScreenshotChosen(ScreenshotPicture(picture)));
      case PickCancelled():
        break; // Keep whatever was there.
      case PickRefused(:final reason):
        _replace(ScreenshotFailed(ScreenshotProblem.fromRefusal(reason)));
    }
  }

  /// Takes a picture shared into the app, or the reason it was refused.
  void receive({PickedPicture? picture, ImageRefusal? refusal}) {
    _generation += 1;
    if (picture != null) {
      _replace(ScreenshotChosen(ScreenshotPicture(picture)));
    } else {
      _replace(
        ScreenshotFailed(
          ScreenshotProblem.fromRefusal(refusal ?? ImageRefusal.unreadable),
        ),
      );
    }
  }

  /// Reads the text of the current picture, on the phone. Only from a tap.
  Future<void> read() async {
    final picture = state.picture;
    if (picture == null || state is ScreenshotReading) {
      return;
    }
    final generation = ++_generation;
    _set(ScreenshotReading(picture));
    final languages = ref.read(ocrLanguagesProvider);
    final outcome = await _platform.recognize(picture.picture.bytes, languages);
    if (generation != _generation) {
      return; // The user moved on; this reading belongs to nothing on screen.
    }
    _set(switch (outcome) {
      RecognitionRead(:final reading) when reading.isEmpty => ScreenshotFailed(
        ScreenshotProblem.noText,
        picture: picture,
      ),
      RecognitionRead(:final reading) => ScreenshotRead(picture, reading),
      RecognitionCancelled() => ScreenshotChosen(picture),
      RecognitionTimedOut() => ScreenshotFailed(
        ScreenshotProblem.timedOut,
        picture: picture,
      ),
      RecognitionRefused(:final reason) => ScreenshotFailed(
        ScreenshotProblem.fromRefusal(reason),
        picture: picture,
      ),
      RecognitionFailed(:final failure) => ScreenshotFailed(
        failure == RecognitionFailure.engineUnavailable
            ? ScreenshotProblem.engineUnavailable
            : ScreenshotProblem.failed,
        picture: picture,
      ),
    });
  }

  /// Stops a reading in progress; the picture stays chosen.
  Future<void> cancel() async {
    if (state is! ScreenshotReading) {
      return;
    }
    await _platform.cancel();
  }

  /// Records that the read text went to the input field for editing.
  void handOver() {
    final current = state;
    if (current is ScreenshotRead) {
      _set(ScreenshotRead(current.picture, current.reading, handedOver: true));
    }
  }

  /// Drops the picture and anything read from it.
  void clear() {
    _generation += 1;
    if (state is ScreenshotReading) {
      unawaited(_platform.cancel());
    }
    _replace(const ScreenshotIdle());
  }

  void _replace(ScreenshotState next) {
    final old = state.picture;
    if (old != null && !identical(old, next.picture)) {
      old.evict();
    }
    _set(next);
  }

  void _set(ScreenshotState next) {
    _held = next.picture;
    state = next;
  }
}

/// Provides the screenshot check.
final screenshotSessionProvider =
    NotifierProvider<ScreenshotSession, ScreenshotState>(ScreenshotSession.new);

/// Whether the session text came from a screenshot and its picture is still
/// held, so S02 and the consent step can say so (and offer the picture for
/// comparison).
bool textCameFromScreenshot(ScreenshotState state) =>
    state is ScreenshotRead && state.handedOver;
