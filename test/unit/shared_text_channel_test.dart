// T213: the platform boundary for shared text (FR-23).
//
// This is the one place untyped data from another app enters PhishGuard, so
// the tests are written from the attacker's side as much as the user's: a
// malformed payload must come back as `null`, never as a thrown exception on
// the UI thread and never as an intake carrying junk.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/ocr/screenshot_channel.dart';
import 'package:phishguard/data/sharing/shared_text_channel.dart';

void main() {
  const shared = 'דחוף! אמתו את פרטי התשלום בקישור.';

  group('tryDecode accepts a well-formed payload', () {
    test('a share payload decodes', () {
      final intake = SharedTextIntake.tryDecode(<Object?, Object?>{
        'id': 1,
        'text': shared,
        'source': 'share',
      });

      expect(intake, isNotNull);
      expect(intake!.id, 1);
      expect(intake.text, shared);
      expect(intake.source, SharedTextSource.share);
    });

    test('a process-text payload decodes', () {
      final intake = SharedTextIntake.tryDecode(<Object?, Object?>{
        'id': 7,
        'text': shared,
        'source': 'processText',
      });

      expect(intake!.source, SharedTextSource.processText);
    });

    test('an unrecognised source falls back to share, not to a crash', () {
      // Forward compatibility: a future platform source must still deliver the
      // text rather than dropping the user's share on the floor.
      final intake = SharedTextIntake.tryDecode(<Object?, Object?>{
        'id': 2,
        'text': shared,
        'source': 'somethingNew',
      });

      expect(intake!.source, SharedTextSource.share);
    });
  });

  group('tryDecode rejects anything unusable', () {
    final rejected = <String, Object?>{
      'null': null,
      'not a map': shared,
      'a list': <Object?>['id', 1],
      'missing id': <Object?, Object?>{'text': shared},
      'missing text': <Object?, Object?>{'id': 1},
      'id of the wrong type': <Object?, Object?>{'id': '1', 'text': shared},
      'text of the wrong type': <Object?, Object?>{'id': 1, 'text': 42},
      'empty text': <Object?, Object?>{'id': 1, 'text': ''},
      'whitespace-only text': <Object?, Object?>{'id': 1, 'text': '   \n\t '},
    };

    for (final entry in rejected.entries) {
      test('${entry.key} decodes to null', () {
        expect(SharedTextIntake.tryDecode(entry.value), isNull);
      });
    }
  });

  group('an intake never leaks the message it carries', () {
    test('toString omits the text (NFR-07)', () {
      const intake = SharedTextIntake(
        id: 3,
        text: 'סיסמה: 123456',
        source: SharedTextSource.share,
      );

      expect(intake.toString(), isNot(contains('123456')));
      expect(intake.toString(), contains('id: 3'));
    });
  });

  group('equality is by value, so dedupe can rely on it', () {
    test('same fields are equal', () {
      expect(
        const SharedTextIntake(
          id: 1,
          text: shared,
          source: SharedTextSource.share,
        ),
        const SharedTextIntake(
          id: 1,
          text: shared,
          source: SharedTextSource.share,
        ),
      );
    });

    test('a different id is a different intake', () {
      expect(
        const SharedTextIntake(
          id: 1,
          text: shared,
          source: SharedTextSource.share,
        ),
        isNot(
          const SharedTextIntake(
            id: 2,
            text: shared,
            source: SharedTextSource.share,
          ),
        ),
      );
    });
  });

  group('a shared picture (Feature 011)', () {
    final png = Uint8List.fromList(<int>[0x89, 0x50, 0x4E, 0x47]);

    test('a checked picture decodes as an image intake', () {
      final intake = SharedIntake.tryDecode(<Object?, Object?>{
        'id': 21,
        'source': 'share',
        'image': <Object?, Object?>{
          'status': 'picked',
          'bytes': png,
          'width': 1080,
          'height': 2400,
        },
      });
      expect(intake, isA<SharedImageIntake>());
      final image = intake! as SharedImageIntake;
      expect(image.id, 21);
      expect(image.picture!.width, 1080);
      expect(image.refusal, isNull);
    });

    test('a refused picture carries the reason, never bytes', () {
      final intake = SharedIntake.tryDecode(<Object?, Object?>{
        'id': 22,
        'image': <Object?, Object?>{'status': 'refused', 'reason': 'too_large'},
      });
      final image = intake! as SharedImageIntake;
      expect(image.picture, isNull);
      expect(image.refusal, ImageRefusal.tooLarge);
    });

    test('a picture payload without an id is dropped', () {
      expect(
        SharedIntake.tryDecode(<Object?, Object?>{
          'image': <Object?, Object?>{'status': 'refused'},
        }),
        isNull,
      );
    });

    test('text payloads still decode as text', () {
      expect(
        SharedIntake.tryDecode(<Object?, Object?>{
          'id': 23,
          'text': shared,
          'source': 'share',
        }),
        isA<SharedTextIntake>(),
      );
    });
  });

  group('PlatformSharedTextChannel over a mock platform side', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    const channel = MethodChannel(kSharedTextChannelName);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
    });

    test('takePending returns what the platform parked', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'takePendingSharedText');
        return <Object?, Object?>{
          'id': 11,
          'text': shared,
          'source': 'share',
        };
      });

      final intake = await PlatformSharedTextChannel().takePending();

      expect(intake!.id, 11);
      expect((intake as SharedTextIntake).text, shared);
    });

    test('takePending is null on a normal launch', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);

      expect(await PlatformSharedTextChannel().takePending(), isNull);
    });

    test('a platform failure is not an app failure', () async {
      // A broken platform side must not take the app down on startup.
      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'BOOM');
      });

      expect(await PlatformSharedTextChannel().takePending(), isNull);
    });

    test('an incoming onSharedText call reaches the stream', () async {
      final subject = PlatformSharedTextChannel();
      addTearDown(subject.dispose);
      final received = <SharedIntake>[];
      final subscription = subject.incoming.listen(received.add);
      addTearDown(subscription.cancel);

      await messenger.handlePlatformMessage(
        kSharedTextChannelName,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('onSharedText', <Object?, Object?>{
            'id': 12,
            'text': shared,
            'source': 'processText',
          }),
        ),
        (_) {},
      );
      await Future<void>.delayed(Duration.zero);

      expect(received, hasLength(1));
      expect(received.single.source, SharedTextSource.processText);
    });

    test('a malformed incoming call is dropped, not forwarded', () async {
      final subject = PlatformSharedTextChannel();
      addTearDown(subject.dispose);
      final received = <SharedIntake>[];
      final subscription = subject.incoming.listen(received.add);
      addTearDown(subscription.cancel);

      await messenger.handlePlatformMessage(
        kSharedTextChannelName,
        const StandardMethodCodec().encodeMethodCall(
          const MethodCall('onSharedText', <Object?, Object?>{'id': 13}),
        ),
        (_) {},
      );
      await Future<void>.delayed(Duration.zero);

      expect(received, isEmpty);
    });
  });
}
