/// Direction of user-supplied message text (NFR-14, FR-29).
///
/// The interface direction follows the chosen interface language, but a
/// message keeps its own: a Hebrew message stays right to left in the English
/// interface, and an English one left to right in the Hebrew interface. The
/// first strong character decides, as in the Unicode bidi algorithm's
/// paragraph rule (P2, P3). An empty or neutral text takes the interface
/// direction, so the hint and caret sit where the interface expects them.
library;

import 'package:flutter/widgets.dart';

/// The paragraph direction for [text], or [fallback] when it has no strong
/// character.
TextDirection contentDirection(String text, TextDirection fallback) {
  for (final rune in text.runes) {
    if (_isStrongRtl(rune)) {
      return TextDirection.rtl;
    }
    if (_isStrongLtr(rune)) {
      return TextDirection.ltr;
    }
  }
  return fallback;
}

bool _isStrongRtl(int c) =>
    (c >= 0x0590 && c <= 0x08FF) || // Hebrew, Arabic, Syriac, Thaana, ...
    (c >= 0xFB1D && c <= 0xFDFF) || // Hebrew and Arabic presentation forms
    (c >= 0xFE70 && c <= 0xFEFF) ||
    (c >= 0x10800 && c <= 0x10FFF) ||
    (c >= 0x1E800 && c <= 0x1EFFF);

final RegExp _letter = RegExp(r'\p{L}', unicode: true);

bool _isStrongLtr(int c) =>
    !_isStrongRtl(c) && _letter.hasMatch(String.fromCharCode(c));
