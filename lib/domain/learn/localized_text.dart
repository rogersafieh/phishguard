/// Features 013 to 015 (PRD Amendment 009): learning content written in both
/// interface languages.
///
/// The quiz questions, the help steps and the scam-types guide are data, not
/// interface strings, so they live in Dart next to the domain types instead of
/// in the ARB files. Pure Dart: no Flutter imports.
library;

/// A piece of content in Hebrew (primary) and English.
class LocalizedText {
  /// Creates a text with its Hebrew and English versions.
  const LocalizedText({required this.he, required this.en});

  /// The Hebrew version, used by default.
  final String he;

  /// The English version.
  final String en;

  /// The version for [languageCode]: English for `en`, Hebrew otherwise, so an
  /// unexpected code falls back to the primary language.
  String of(String languageCode) => languageCode == 'en' ? en : he;
}
