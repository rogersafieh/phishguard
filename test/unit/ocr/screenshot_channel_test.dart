// Feature 011: the platform boundary for picking and reading pictures.
//
// Every reply from the platform is decoded defensively: anything malformed is
// a refusal or a failure, never text.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/ocr/screenshot_channel.dart';
import 'package:phishguard/domain/ocr/ocr_reading.dart';

import '../../support/fake_screenshot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const all = {OcrLanguage.hebrew, OcrLanguage.arabic, OcrLanguage.english};

  group('PickOutcome.decode', () {
    test('a picked picture', () {
      final outcome = PickOutcome.decode({
        'status': 'picked',
        'bytes': kTinyPng,
        'width': 1,
        'height': 1,
      });
      expect(outcome, isA<PickedOutcome>());
      expect((outcome as PickedOutcome).picture.bytes, kTinyPng);
    });

    test('a picked reply without bytes is unreadable, not a picture', () {
      final outcome = PickOutcome.decode({'status': 'picked', 'width': 1});
      expect((outcome as PickRefused).reason, ImageRefusal.unreadable);
    });

    test('cancelled and busy mean nothing was chosen', () {
      expect(PickOutcome.decode({'status': 'cancelled'}), isA<PickCancelled>());
      expect(PickOutcome.decode({'status': 'busy'}), isA<PickCancelled>());
    });

    test('each refusal reason, and anything unknown as unreadable', () {
      ImageRefusal reason(Object? wire) => (PickOutcome.decode({
        'status': 'refused',
        'reason': wire,
      }) as PickRefused).reason;
      expect(reason('too_large'), ImageRefusal.tooLarge);
      expect(reason('unsupported'), ImageRefusal.unsupported);
      expect(reason('damaged'), ImageRefusal.damaged);
      expect(reason('no_picker'), ImageRefusal.noPicker);
      expect(reason('surprise'), ImageRefusal.unreadable);
      expect(
        (PickOutcome.decode('not a map') as PickRefused).reason,
        ImageRefusal.unreadable,
      );
    });

    test('a picture never prints its bytes', () {
      expect(tinyPicture().toString(), 'PickedPicture(1x1, 70 bytes)');
    });
  });

  group('RecognitionOutcome.decode', () {
    test('a reading, with the engine marks gone from text and words', () {
      final lrm = String.fromCharCode(0x200E);
      final rlm = String.fromCharCode(0x200F);
      final outcome = RecognitionOutcome.decode({
        'status': 'read',
        'text': 'היכנסו ל-${lrm}https://x.example/a$rlm',
        'words': [
          {'text': 'היכנסו', 'confidence': 93.0},
          {'text': 'ל-${lrm}https://x.example/a$rlm', 'confidence': 74},
          {'text': 7, 'confidence': 1}, // malformed: skipped
        ],
        'meanConfidence': 88,
        'durationMs': 412,
        'inverted': true,
        'secondReading': true,
        'keptSecondReading': true,
      }, all);
      final reading = (outcome as RecognitionRead).reading;
      expect(reading.text, 'היכנסו ל-https://x.example/a');
      expect(reading.words.map((w) => w.text), [
        'היכנסו',
        'ל-https://x.example/a',
      ]);
      expect(reading.uncertainWords, ['ל-https://x.example/a']);
      expect(reading.duration, const Duration(milliseconds: 412));
      expect(reading.inverted, isTrue);
      expect(reading.upscaled, isFalse);
      expect(reading.secondReading, isTrue);
      expect(reading.keptSecondReading, isTrue);
      expect(reading.languages, all);
    });

    test('a malformed reading is a failure, never text', () {
      for (final payload in <Object?>[
        null,
        'text',
        {'status': 'read', 'text': 'x'},
        {
          'status': 'read',
          'text': 'x',
          'words': <Object>[],
          'meanConfidence': 'high',
        },
      ]) {
        expect(
          RecognitionOutcome.decode(payload, all),
          isA<RecognitionFailed>(),
          reason: '$payload',
        );
      }
    });

    test('cancelled, timed out, refused and failed', () {
      expect(
        RecognitionOutcome.decode({'status': 'cancelled'}, all),
        isA<RecognitionCancelled>(),
      );
      expect(
        RecognitionOutcome.decode({'status': 'timeout'}, all),
        isA<RecognitionTimedOut>(),
      );
      expect(
        (RecognitionOutcome.decode({
          'status': 'refused',
          'reason': 'damaged',
        }, all) as RecognitionRefused).reason,
        ImageRefusal.damaged,
      );
      expect(
        (RecognitionOutcome.decode({
          'status': 'failed',
          'reason': 'engine_unavailable',
        }, all) as RecognitionFailed).failure,
        RecognitionFailure.engineUnavailable,
      );
      expect(
        (RecognitionOutcome.decode({
          'status': 'failed',
          'reason': 'busy',
        }, all) as RecognitionFailed).failure,
        RecognitionFailure.engine,
      );
    });
  });

  group('MethodChannelScreenshotPlatform', () {
    const channel = MethodChannel(kScreenshotChannelName);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('languages go in a fixed order, whatever the set order', () async {
      Object? sent;
      messenger.setMockMethodCallHandler(channel, (call) async {
        sent = call.arguments;
        return {'status': 'cancelled'};
      });
      await MethodChannelScreenshotPlatform().recognize(kTinyPng, {
        OcrLanguage.english,
        OcrLanguage.hebrew,
      });
      expect((sent! as Map)['languages'], ['heb', 'eng']);
    });

    test('no platform side: no picker, no engine', () async {
      // No handler registered: MissingPluginException.
      final platform = MethodChannelScreenshotPlatform();
      expect(
        ((await platform.pick()) as PickRefused).reason,
        ImageRefusal.noPicker,
      );
      expect(
        ((await platform.recognize(
          kTinyPng,
          all,
        )) as RecognitionFailed).failure,
        RecognitionFailure.engineUnavailable,
      );
      await platform.cancel(); // Does not throw.
    });

    test('a platform error is a refusal or a failure, not a crash', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'BOOM');
      });
      final platform = MethodChannelScreenshotPlatform();
      expect(
        ((await platform.pick()) as PickRefused).reason,
        ImageRefusal.unreadable,
      );
      expect(
        ((await platform.recognize(
          kTinyPng,
          all,
        )) as RecognitionFailed).failure,
        RecognitionFailure.engine,
      );
      await platform.cancel();
    });
  });
}
