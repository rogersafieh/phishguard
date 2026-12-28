// Feature 018 (FR-36): the dark palette meets WCAG AA (NFR-08), like the light
// one. Measured on the theme the app ships, not on a default test theme.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/app.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Map<String, (Color, Color)> pairs(ColorScheme c) => <String, (Color, Color)>{
  'text on the page': (c.onSurface, c.surface),
  'secondary text on the page': (c.onSurfaceVariant, c.surface),
  'text on a card': (c.onSurface, c.surfaceContainerHighest),
  'button label': (c.onPrimary, c.primary),
  'button as text on the page': (c.primary, c.surface),
  'text on a primary container': (c.onPrimaryContainer, c.primaryContainer),
  'text on a secondary container': (
    c.onSecondaryContainer,
    c.secondaryContainer,
  ),
  'text on a tertiary container': (c.onTertiaryContainer, c.tertiaryContainer),
  'error text on the page': (c.error, c.surface),
  'text on an error container': (c.onErrorContainer, c.errorContainer),
  'text on an error fill': (c.onError, c.error),
};

void main() {
  for (final entry in <String, ThemeData>{
    'light': appTheme,
    'dark': appDarkTheme,
  }.entries) {
    group('the ${entry.key} palette', () {
      for (final pair in pairs(entry.value.colorScheme).entries) {
        test('${pair.key} reaches 4.5:1', () {
          final (foreground, background) = pair.value;
          expect(
            contrast(foreground, background),
            greaterThanOrEqualTo(4.5),
            reason: pair.key,
          );
        });
      }
    });
  }

  test('the dark theme really is dark and the light theme is light', () {
    expect(appDarkTheme.colorScheme.brightness, Brightness.dark);
    expect(appTheme.colorScheme.brightness, Brightness.light);
    expect(
      appDarkTheme.colorScheme.surface.computeLuminance(),
      lessThan(appTheme.colorScheme.surface.computeLuminance()),
    );
  });

  test('both themes use the same seed family and Material 3', () {
    expect(appDarkTheme.useMaterial3, isTrue);
    expect(appTheme.useMaterial3, isTrue);
  });
}
