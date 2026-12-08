/// The platform boundary for screenshots and on-device text recognition
/// (FR-03, FR-05, PRD Amendment 008).
///
/// Picking needs no Android permission (the system photo picker). Recognition
/// runs on the phone. Nothing here, or on the platform side, sends the picture
/// or the text anywhere, writes the picture to a file, or logs either.
///
/// An interface, so the screens and the session can be tested with a fake.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/domain/ocr/ocr_reading.dart';

/// The channel name shared with `ScreenshotOcr.kt`.
const String kScreenshotChannelName = 'phishguard/screenshot';

/// Why a picture was not taken.
enum ImageRefusal {
  /// Over 10 MB, or too many pixels.
  tooLarge,

  /// Not PNG or JPEG.
  unsupported,

  /// Not decodable as a picture.
  damaged,

  /// The picture could not be read from where it was.
  unreadable,

  /// No picker could be opened.
  noPicker;

  /// Decodes a platform reason; anything unknown counts as [unreadable].
  static ImageRefusal fromWire(Object? reason) => switch (reason) {
    'too_large' => tooLarge,
    'unsupported' => unsupported,
    'damaged' => damaged,
    'no_picker' => noPicker,
    _ => unreadable,
  };
}

/// A picture in memory. Never written anywhere.
@immutable
class PickedPicture {
  /// Creates a [PickedPicture].
  const PickedPicture({
    required this.bytes,
    required this.width,
    required this.height,
  });

  /// The encoded picture (PNG or JPEG).
  final Uint8List bytes;

  /// Width in pixels.
  final int width;

  /// Height in pixels.
  final int height;

  @override
  String toString() => 'PickedPicture(${width}x$height, ${bytes.length} bytes)';
}

/// The result of asking the user for a picture.
sealed class PickOutcome {
  const PickOutcome();

  /// Decodes a platform reply defensively: anything malformed is a refusal.
  static PickOutcome decode(Object? payload) {
    if (payload is! Map) {
      return const PickRefused(ImageRefusal.unreadable);
    }
    switch (payload['status']) {
      case 'picked':
        final bytes = payload['bytes'];
        final width = payload['width'];
        final height = payload['height'];
        if (bytes is Uint8List && width is int && height is int) {
          return PickedOutcome(
            PickedPicture(bytes: bytes, width: width, height: height),
          );
        }
        return const PickRefused(ImageRefusal.unreadable);
      case 'cancelled':
      case 'busy':
        return const PickCancelled();
      default:
        return PickRefused(ImageRefusal.fromWire(payload['reason']));
    }
  }
}

/// The user chose a picture that passed the checks.
class PickedOutcome extends PickOutcome {
  /// Creates a [PickedOutcome].
  const PickedOutcome(this.picture);

  /// The picture.
  final PickedPicture picture;
}

/// The user closed the picker without choosing.
class PickCancelled extends PickOutcome {
  /// Creates a [PickCancelled].
  const PickCancelled();
}

/// The chosen picture was refused.
class PickRefused extends PickOutcome {
  /// Creates a [PickRefused].
  const PickRefused(this.reason);

  /// Why.
  final ImageRefusal reason;
}

/// Why a reading did not produce text.
enum RecognitionFailure {
  /// The models could not be made ready, or the engine could not start.
  engineUnavailable,

  /// The engine failed while reading.
  engine,
}

/// The result of one reading.
sealed class RecognitionOutcome {
  const RecognitionOutcome();

  /// Decodes a platform reply defensively: anything malformed is a failure.
  static RecognitionOutcome decode(
    Object? payload,
    Set<OcrLanguage> languages,
  ) {
    if (payload is! Map) {
      return const RecognitionFailed(RecognitionFailure.engine);
    }
    switch (payload['status']) {
      case 'read':
        final text = payload['text'];
        final rawWords = payload['words'];
        final mean = payload['meanConfidence'];
        final duration = payload['durationMs'];
        if (text is! String || rawWords is! List || mean is! int) {
          return const RecognitionFailed(RecognitionFailure.engine);
        }
        return RecognitionRead(
          OcrReading(
            text: text,
            words: [
              for (final entry in rawWords)
                if (entry is Map &&
                    entry['text'] is String &&
                    entry['confidence'] is num)
                  OcrWord(
                    text: withoutEngineMarks(entry['text'] as String),
                    confidence: (entry['confidence'] as num).toDouble(),
                  ),
            ],
            meanConfidence: mean,
            duration: Duration(milliseconds: duration is int ? duration : 0),
            languages: languages,
            inverted: payload['inverted'] == true,
            upscaled: payload['upscaled'] == true,
            secondReading: payload['secondReading'] == true,
            keptSecondReading: payload['keptSecondReading'] == true,
          ),
        );
      case 'cancelled':
        return const RecognitionCancelled();
      case 'timeout':
        return const RecognitionTimedOut();
      case 'refused':
        return RecognitionRefused(ImageRefusal.fromWire(payload['reason']));
      default:
        return RecognitionFailed(
          payload['reason'] == 'engine_unavailable'
              ? RecognitionFailure.engineUnavailable
              : RecognitionFailure.engine,
        );
    }
  }
}

/// Text was read (it may be empty).
class RecognitionRead extends RecognitionOutcome {
  /// Creates a [RecognitionRead].
  const RecognitionRead(this.reading);

  /// What was read.
  final OcrReading reading;
}

/// The user stopped the reading.
class RecognitionCancelled extends RecognitionOutcome {
  /// Creates a [RecognitionCancelled].
  const RecognitionCancelled();
}

/// The reading took more than 30 seconds and was stopped (NFR-02).
class RecognitionTimedOut extends RecognitionOutcome {
  /// Creates a [RecognitionTimedOut].
  const RecognitionTimedOut();
}

/// The picture was refused when it came to be read.
class RecognitionRefused extends RecognitionOutcome {
  /// Creates a [RecognitionRefused].
  const RecognitionRefused(this.reason);

  /// Why.
  final ImageRefusal reason;
}

/// The engine could not read.
class RecognitionFailed extends RecognitionOutcome {
  /// Creates a [RecognitionFailed].
  const RecognitionFailed(this.failure);

  /// Why.
  final RecognitionFailure failure;
}

/// Picks pictures and reads their text, on the phone.
abstract interface class ScreenshotPlatform {
  /// Opens the system picker and returns what the user chose.
  Future<PickOutcome> pick();

  /// Reads the text in [bytes] with the models for [languages].
  Future<RecognitionOutcome> recognize(
    Uint8List bytes,
    Set<OcrLanguage> languages,
  );

  /// Stops a reading in progress, if any.
  Future<void> cancel();
}

/// The real [ScreenshotPlatform], over a [MethodChannel].
class MethodChannelScreenshotPlatform implements ScreenshotPlatform {
  /// Creates the platform over [channel].
  MethodChannelScreenshotPlatform({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(kScreenshotChannelName);

  final MethodChannel _channel;

  @override
  Future<PickOutcome> pick() async {
    try {
      return PickOutcome.decode(await _channel.invokeMethod<Object?>('pick'));
    } on MissingPluginException {
      return const PickRefused(ImageRefusal.noPicker);
    } on PlatformException {
      return const PickRefused(ImageRefusal.unreadable);
    }
  }

  @override
  Future<RecognitionOutcome> recognize(
    Uint8List bytes,
    Set<OcrLanguage> languages,
  ) async {
    try {
      final payload = await _channel.invokeMethod<Object?>(
        'recognize',
        <String, Object?>{
          'bytes': bytes,
          'languages': [
            for (final language in OcrLanguage.values)
              if (languages.contains(language)) language.code,
          ],
        },
      );
      return RecognitionOutcome.decode(payload, languages);
    } on MissingPluginException {
      return const RecognitionFailed(RecognitionFailure.engineUnavailable);
    } on PlatformException {
      return const RecognitionFailed(RecognitionFailure.engine);
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await _channel.invokeMethod<void>('cancel');
    } on MissingPluginException {
      // Nothing is running without a platform side.
    } on PlatformException {
      // Best effort: the 30-second stop still applies.
    }
  }
}

/// Provides the app's [ScreenshotPlatform]. Overridden with a fake in tests.
final screenshotPlatformProvider = Provider<ScreenshotPlatform>(
  (ref) => MethodChannelScreenshotPlatform(),
);
