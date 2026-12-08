// Feature 011: the screenshot check's state, over a fake platform.
//
// Choosing a picture never starts reading; a late reading for a picture the
// user moved on from is ignored; clearing the session drops the picture.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/ocr/screenshot_channel.dart';
import 'package:phishguard/domain/ocr/ocr_reading.dart';
import 'package:phishguard/features/input/input_controller.dart';
import 'package:phishguard/features/screenshot/screenshot_session.dart';

import '../../support/fake_screenshot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeScreenshotPlatform platform;
  late ProviderContainer container;

  setUp(() {
    platform = FakeScreenshotPlatform();
    container = ProviderContainer(
      overrides: [screenshotPlatformProvider.overrideWithValue(platform)],
    );
    addTearDown(container.dispose);
  });

  ScreenshotSession session() =>
      container.read(screenshotSessionProvider.notifier);
  ScreenshotState state() => container.read(screenshotSessionProvider);

  test('starts idle; choosing a picture does not read it', () async {
    expect(state(), isA<ScreenshotIdle>());
    await session().pick();
    expect(state(), isA<ScreenshotChosen>());
    expect(state().picture!.picture.bytes, kTinyPng);
    expect(platform.readings, 0);
  });

  test('closing the picker keeps whatever was there', () async {
    await session().pick();
    final chosen = state();
    platform.nextPick = const PickCancelled();
    await session().pick();
    expect(state(), same(chosen));
  });

  test('a refused picture is a problem with no picture', () async {
    platform.nextPick = const PickRefused(ImageRefusal.tooLarge);
    await session().pick();
    final failed = state() as ScreenshotFailed;
    expect(failed.problem, ScreenshotProblem.tooLarge);
    expect(failed.picture, isNull);
  });

  test('reading: chosen, reading, then the text for review', () async {
    platform.holdReading = true;
    await session().pick();
    final reading = session().read();
    expect(state(), isA<ScreenshotReading>());
    platform.finishReading();
    await reading;
    final read = state() as ScreenshotRead;
    expect(read.reading.text, 'שלום, זו הודעת בדיקה');
    expect(read.handedOver, isFalse);
    expect(textCameFromScreenshot(state()), isFalse);
  });

  test('the languages chosen are the ones the engine gets', () async {
    container.read(ocrLanguagesProvider.notifier).toggle(OcrLanguage.arabic);
    await session().pick();
    await session().read();
    expect(platform.lastLanguages, {OcrLanguage.hebrew, OcrLanguage.english});
  });

  test('a second tap while reading starts nothing', () async {
    platform.holdReading = true;
    await session().pick();
    final first = session().read();
    await session().read();
    expect(platform.readings, 1);
    platform.finishReading();
    await first;
  });

  test(
    'no text found, timed out, failed: problems that keep the picture',
    () async {
      await session().pick();
      final cases = <RecognitionOutcome, ScreenshotProblem>{
        RecognitionRead(readingOf('  ')): ScreenshotProblem.noText,
        const RecognitionTimedOut(): ScreenshotProblem.timedOut,
        const RecognitionFailed(RecognitionFailure.engine):
            ScreenshotProblem.failed,
        const RecognitionFailed(RecognitionFailure.engineUnavailable):
            ScreenshotProblem.engineUnavailable,
        const RecognitionRefused(ImageRefusal.damaged):
            ScreenshotProblem.damaged,
      };
      for (final MapEntry(key: outcome, value: problem) in cases.entries) {
        platform.nextReading = outcome;
        await session().read();
        final failed = state() as ScreenshotFailed;
        expect(failed.problem, problem);
        expect(failed.picture, isNotNull);
      }
    },
  );

  test('stopping a reading goes back to the chosen picture', () async {
    platform.holdReading = true;
    await session().pick();
    final reading = session().read();
    await session().cancel();
    await reading;
    expect(platform.cancels, 1);
    expect(state(), isA<ScreenshotChosen>());
  });

  test('a reading that ends after clearing is ignored', () async {
    platform.holdReading = true;
    await session().pick();
    final reading = session().read();
    session().clear();
    platform.finishReading(RecognitionRead(readingOf('late text')));
    await reading;
    expect(state(), isA<ScreenshotIdle>());
  });

  test(
    'a reading that ends after another picture arrived is ignored',
    () async {
      platform.holdReading = true;
      await session().pick();
      final reading = session().read();
      session().receive(picture: tinyPicture());
      final next = state();
      platform.finishReading(RecognitionRead(readingOf('old picture text')));
      await reading;
      expect(state(), same(next));
      expect(state(), isA<ScreenshotChosen>());
    },
  );

  test(
    'handing the text over is remembered until the session is cleared',
    () async {
      await session().pick();
      await session().read();
      session().handOver();
      expect(textCameFromScreenshot(state()), isTrue);
      session().clear();
      expect(state(), isA<ScreenshotIdle>());
      expect(textCameFromScreenshot(state()), isFalse);
    },
  );

  test('resetting the input drops the picture with the text', () async {
    await session().pick();
    await session().read();
    session().handOver();
    container.read(inputControllerProvider.notifier).reset();
    expect(state(), isA<ScreenshotIdle>());
  });

  test('a shared picture, or the reason it was refused', () {
    session().receive(picture: tinyPicture());
    expect(state(), isA<ScreenshotChosen>());
    session().receive(refusal: ImageRefusal.unsupported);
    expect(
      (state() as ScreenshotFailed).problem,
      ScreenshotProblem.unsupported,
    );
    session().receive();
    expect((state() as ScreenshotFailed).problem, ScreenshotProblem.unreadable);
  });

  group('OcrLanguages', () {
    test('all three by default; the last one cannot be turned off', () {
      final languages = container.read(ocrLanguagesProvider.notifier);
      expect(container.read(ocrLanguagesProvider), OcrLanguage.values.toSet());
      languages
        ..toggle(OcrLanguage.arabic)
        ..toggle(OcrLanguage.english)
        ..toggle(OcrLanguage.hebrew);
      expect(container.read(ocrLanguagesProvider), {OcrLanguage.hebrew});
      languages.toggle(OcrLanguage.arabic);
      expect(container.read(ocrLanguagesProvider), {
        OcrLanguage.hebrew,
        OcrLanguage.arabic,
      });
    });
  });
}
