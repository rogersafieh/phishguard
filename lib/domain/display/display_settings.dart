/// Feature 018 (FR-36, PRD Amendment 010): display mode and text size.
///
/// Pure Dart: no Flutter, no storage. Two short choices, each with a stable
/// code that is the only thing ever written to the phone. The text scale is
/// clamped so the app never grows past the size its screens are tested at.
library;

/// How the app picks light or dark.
enum DisplayMode {
  /// Follow the device setting. The default.
  system('system'),

  /// Always light.
  light('light'),

  /// Always dark.
  dark('dark');

  DisplayMode(this.code);

  /// The code stored on the phone.
  final String code;

  /// The mode for a stored [code], or `null` when it is missing or unknown (a
  /// stale or edited value falls back to the default instead of failing).
  static DisplayMode? fromCode(String? code) {
    for (final mode in DisplayMode.values) {
      if (mode.code == code) {
        return mode;
      }
    }
    return null;
  }
}

/// How large the app's text is, on top of the device's own text size.
enum TextSizeChoice {
  /// As the device sets it. The default.
  standard('standard', 1),

  /// A quarter larger.
  large('large', 1.25),

  /// Half as large again.
  larger('larger', 1.5);

  TextSizeChoice(this.code, this.factor);

  /// The code stored on the phone.
  final String code;

  /// What the device's text scale is multiplied by.
  final double factor;

  /// The size for a stored [code], or `null` when it is missing or unknown.
  static TextSizeChoice? fromCode(String? code) {
    for (final size in TextSizeChoice.values) {
      if (size.code == code) {
        return size;
      }
    }
    return null;
  }
}

/// The smallest text scale the app uses, whatever the device asks for.
const double kMinTextScale = 0.85;

/// The largest text scale the app uses. The screens are tested up to here.
const double kMaxTextScale = 2;

/// The two choices together.
class DisplaySettings {
  /// Creates settings; both default to "as the device sets it".
  const DisplaySettings({
    this.mode = DisplayMode.system,
    this.textSize = TextSizeChoice.standard,
  });

  /// Light, dark or follow the device.
  final DisplayMode mode;

  /// How large the text is.
  final TextSizeChoice textSize;

  /// Whether both choices are the defaults.
  bool get isDefault =>
      mode == DisplayMode.system && textSize == TextSizeChoice.standard;

  /// A copy with some choices changed.
  DisplaySettings copyWith({DisplayMode? mode, TextSizeChoice? textSize}) =>
      DisplaySettings(
        mode: mode ?? this.mode,
        textSize: textSize ?? this.textSize,
      );
}

/// The text scale to use: the device's [systemScale] times the user's choice,
/// held between [kMinTextScale] and [kMaxTextScale].
///
/// A device already at 2.0 stays at 2.0 whatever the user picks: the cap is on
/// the result, not on the choice.
double effectiveTextScale(double systemScale, TextSizeChoice choice) {
  final scale = systemScale * choice.factor;
  if (scale.isNaN) {
    return 1;
  }
  return scale.clamp(kMinTextScale, kMaxTextScale);
}
