// Dense test data: one sample per line is easier to review than wrapped.
// ignore_for_file: lines_longer_than_80_chars

// Synthetic chat screenshots for the on-device OCR tests (Feature 011).
//
// Drawn on the device with Flutter's own text engine and the phone's fonts,
// then encoded as PNG: no real message, no personal data, nothing read from
// storage. Every link uses the reserved `.example` domain.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// One synthetic screenshot and the text drawn on it.
class SyntheticShot {
  /// Creates a [SyntheticShot].
  const SyntheticShot({
    required this.name,
    required this.messages,
    this.rtl = false,
    this.dark = false,
    this.width = 1080,
    this.fontSize = 40,
    this.degrade = 1,
    this.minHeight = 0,
    this.lineHeight = 1.35,
  });

  /// A short name for reports.
  final String name;

  /// The bubbles' texts, top to bottom.
  final List<String> messages;

  /// Whether the bubbles are right to left.
  final bool rtl;

  /// Light text on a dark background (dark mode).
  final bool dark;

  /// Width in pixels.
  final int width;

  /// Font size in pixels.
  final double fontSize;

  /// Draw at 1/[degrade] of the size, then scale back up with low-quality
  /// filtering: a screenshot that was shrunk and re-shared.
  final int degrade;

  /// The picture is at least this tall (a full phone screen is 2400).
  final int minHeight;

  /// Line height as a multiple of the font size.
  final double lineHeight;

  /// Everything drawn, in reading order.
  String get truth => ['12:30', 'Info', ...messages].join('\n');
}

/// Renders [shot] to PNG bytes.
Future<Uint8List> renderShot(SyntheticShot shot) async {
  final scale = 1 / shot.degrade;
  final width = shot.width * scale;
  final fontSize = shot.fontSize * scale;
  final background = shot.dark ? const ui.Color(0xFF121212) : const ui.Color(0xFFFFFFFF);
  final ink = shot.dark ? const ui.Color(0xFFE6E6E6) : const ui.Color(0xFF111111);
  final bubble = shot.dark ? const ui.Color(0xFF263238) : const ui.Color(0xFFE8EEF2);
  final direction = shot.rtl ? ui.TextDirection.rtl : ui.TextDirection.ltr;
  final margin = 32 * scale;

  ui.Paragraph paragraph(String text, double size, double maxWidth, ui.TextDirection dir) {
    final builder = ui.ParagraphBuilder(
      ui.ParagraphStyle(textDirection: dir, fontSize: size, height: shot.lineHeight),
    )
      ..pushStyle(ui.TextStyle(color: ink, fontSize: size))
      ..addText(text);
    return builder.build()..layout(ui.ParagraphConstraints(width: maxWidth));
  }

  final status = paragraph('12:30', fontSize * 0.8, width - 2 * margin, ui.TextDirection.ltr);
  final sender = paragraph('Info', fontSize * 0.9, width - 2 * margin, ui.TextDirection.ltr);
  final bubbleWidth = width * 0.8;
  final bodies = [
    for (final message in shot.messages)
      paragraph(message, fontSize, bubbleWidth - 2 * margin, direction),
  ];
  var height = margin * 2 + status.height + sender.height + margin;
  for (final body in bodies) {
    height += body.height + margin * 3;
  }
  height = math.max(height, shot.minHeight * scale);

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)
    ..drawRect(ui.Rect.fromLTWH(0, 0, width, height), ui.Paint()..color = background);
  var y = margin;
  canvas.drawParagraph(status, ui.Offset(margin, y));
  y += status.height + margin;
  canvas.drawParagraph(sender, ui.Offset(margin, y));
  y += sender.height + margin;
  for (final body in bodies) {
    final left = shot.rtl ? width - margin - bubbleWidth : margin;
    canvas
      ..drawRRect(
        ui.RRect.fromRectAndRadius(
          ui.Rect.fromLTWH(left, y, bubbleWidth, body.height + margin * 2),
          ui.Radius.circular(24 * scale),
        ),
        ui.Paint()..color = bubble,
      )
      ..drawParagraph(body, ui.Offset(left + margin, y + margin));
    y += body.height + margin * 3;
  }
  var image = await recorder.endRecording().toImage(width.round(), height.round());

  if (shot.degrade > 1) {
    final up = ui.PictureRecorder();
    ui.Canvas(up).drawImageRect(
      image,
      ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      ui.Rect.fromLTWH(0, 0, shot.width.toDouble(), height / scale),
      ui.Paint()..filterQuality = ui.FilterQuality.low,
    );
    image = await up.endRecording().toImage(shot.width, (height / scale).round());
  }
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

/// Character error rate of [read] against [truth], whitespace collapsed.
double characterErrorRate(String read, String truth) {
  String norm(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();
  final a = norm(read).runes.toList();
  final b = norm(truth).runes.toList();
  if (b.isEmpty) {
    return a.isEmpty ? 0 : 1;
  }
  var previous = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final current = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      current[j] = math.min(
        math.min(current[j - 1] + 1, previous[j] + 1),
        previous[j - 1] + cost,
      );
    }
    previous = current;
  }
  return previous[b.length] / b.length;
}

const String kHebrew =
    'דחוף: החבילה שלך מעוכבת במכס. לשחרור יש לשלם עד הערב דרך הקישור. אחרת היא תוחזר לשולח.';
const String kEnglish =
    'URGENT: your parcel is held at customs. Pay the release fee by tonight at https://parcel-pay.example/il or it will be returned.';
const String kArabic =
    'عاجل: طردك محتجز في الجمارك. ادفع رسوم الإفراج الليلة وإلا سيعاد إلى المرسل.';
const String kMixedHebrewEnglish =
    'החשבון שלך ב-Netflix הושעה. לעדכון פרטי התשלום היכנסו ל-https://netflix-billing.example/login עוד היום.';
const String kMixedArabicEnglish =
    'تم تعليق حسابك في PayPal. قم بالتحديث عبر https://paypal-secure.example/verify اليوم.';

/// The corpus: each script alone, mixed lines, dark mode, a shrunk and
/// re-shared picture, small text, and a full, dense phone screen.
const List<SyntheticShot> kCorpus = [
  SyntheticShot(name: 'hebrew', messages: [kHebrew], rtl: true),
  SyntheticShot(name: 'english', messages: [kEnglish]),
  SyntheticShot(name: 'arabic', messages: [kArabic], rtl: true),
  SyntheticShot(name: 'mixed-he-en', messages: [kMixedHebrewEnglish], rtl: true),
  SyntheticShot(name: 'mixed-ar-en', messages: [kMixedArabicEnglish], rtl: true),
  SyntheticShot(name: 'hebrew-dark', messages: [kHebrew], rtl: true, dark: true),
  SyntheticShot(name: 'english-dark', messages: [kEnglish], dark: true),
  SyntheticShot(name: 'hebrew-shrunk', messages: [kHebrew], rtl: true, degrade: 3),
  SyntheticShot(name: 'english-shrunk', messages: [kEnglish], degrade: 3),
  SyntheticShot(name: 'hebrew-small', messages: [kHebrew], rtl: true, fontSize: 26),
  // Sizes at which the Arabic model dropped a whole line in one reading
  // (research.md, R-011-OCR-4).
  SyntheticShot(name: 'arabic-34', messages: [kArabic], rtl: true, fontSize: 34),
  SyntheticShot(name: 'arabic-48', messages: [kArabic], rtl: true, fontSize: 48),
  SyntheticShot(name: 'arabic-dark', messages: [kArabic], rtl: true, dark: true),
  SyntheticShot(name: 'arabic-1440', messages: [kArabic], rtl: true, width: 1440, fontSize: 54),
  SyntheticShot(
    name: 'full-screen-dense',
    messages: [kHebrew, kMixedHebrewEnglish, kHebrew, kMixedHebrewEnglish, kHebrew],
    rtl: true,
    minHeight: 2400,
  ),
];
