/// Feature 006 (FR-26): the one normalisation pipeline, for rules and input.
///
/// Applied to a COPY used only for matching; displayed text is never altered
/// (NFR-14). Pure: no I/O, no network, no storage.
///
/// This is a DOCUMENTED SUBSET of Unicode NFKC compatibility folding plus the
/// Hebrew and Arabic rules of plan §3. Dart has no built-in normaliser and no
/// new dependency is approved, so characters outside the listed ranges are not
/// folded. Cross-script confusables are deliberately NOT folded (plan §3 step
/// 8): lookalike detection is FR-24's job.
library;

/// The longest input examined, in UTF-16 code units. A longer message is
/// truncated by the caller and a coverage limitation says so.
const int maxInputCodeUnits = 20000;

/// Returns [input] normalised for matching: folded, stripped of invisible and
/// format characters, case-folded, with whitespace collapsed and trimmed.
///
/// With [keepLineBreaks] a run of line terminators is kept as ONE line feed
/// (instead of being folded into a space). Only the clause logic uses that
/// form, so a line break can end a clause; phrase matching elsewhere never
/// sees it.
String normaliseForMatching(String input, {bool keepLineBreaks = false}) {
  final out = StringBuffer();
  var pendingSpace = false;
  var pendingBreak = false;
  var wroteAny = false;
  for (final cp in input.runes) {
    if (keepLineBreaks && _isLineBreak(cp)) {
      pendingBreak = wroteAny;
      continue;
    }
    final folded = _foldRune(cp);
    for (final r in folded.runes) {
      if (r == 0x20) {
        pendingSpace = wroteAny;
      } else {
        if (pendingBreak) {
          out.write('\n');
        } else if (pendingSpace) {
          out.write(' ');
        }
        pendingSpace = false;
        pendingBreak = false;
        out.writeCharCode(r);
        wroteAny = true;
      }
    }
  }
  // Latin case-folding; a dotted capital I lowercases to i + U+0307, which is
  // an invisible mark here, so it is removed.
  return out.toString().toLowerCase().replaceAll('\u0307', '');
}

/// Truncates [input] to [maxInputCodeUnits] without splitting a surrogate pair.
/// Returns the (possibly shortened) text and whether it was truncated.
(String text, bool truncated) boundInput(String input) {
  if (input.length <= maxInputCodeUnits) return (input, false);
  var end = maxInputCodeUnits;
  final last = input.codeUnitAt(end - 1);
  if (last >= 0xD800 && last <= 0xDBFF) end -= 1;
  return (input.substring(0, end), true);
}

bool _isLineBreak(int cp) =>
    cp == 0x0A ||
    cp == 0x0B ||
    cp == 0x0C ||
    cp == 0x0D ||
    cp == 0x85 ||
    cp == 0x2028 ||
    cp == 0x2029;

bool _inRange(int cp, int lo, int hi) => cp >= lo && cp <= hi;

String _foldRune(int cp) {
  if (cp < 0x80) {
    if (cp == 0x20) return ' ';
    if (cp >= 0x09 && cp <= 0x0D) return ' ';
    if (cp < 0x20 || cp == 0x7F) return '';
    return String.fromCharCode(cp);
  }
  // Unpaired surrogates cannot be encoded.
  if (_inRange(cp, 0xD800, 0xDFFF)) return '';
  if (_isSpace(cp)) return ' ';
  if (_isInvisible(cp)) return '';

  // Fullwidth ASCII forms.
  if (_inRange(cp, 0xFF01, 0xFF5E)) return String.fromCharCode(cp - 0xFEE0);
  // Latin ligatures.
  if (_inRange(cp, 0xFB00, 0xFB06)) return _latinLigatures[cp - 0xFB00];
  // Mathematical alphanumerics (bold, italic, script, fraktur, monospace...).
  if (_inRange(cp, 0x1D400, 0x1D6A3)) {
    final i = (cp - 0x1D400) % 52;
    return String.fromCharCode(i < 26 ? 0x41 + i : 0x61 + i - 26);
  }
  if (cp == 0x1D6A4) return 'i';
  if (cp == 0x1D6A5) return 'j';
  if (_inRange(cp, 0x1D7CE, 0x1D7FF)) {
    return String.fromCharCode(0x30 + (cp - 0x1D7CE) % 10);
  }

  // Hebrew presentation forms.
  if (_inRange(cp, 0xFB1D, 0xFB4F)) return _hebrewPresentation[cp] ?? '';
  // Arabic presentation forms B (and the Allah ligature).
  if (_inRange(cp, 0xFE70, 0xFEFC)) return _arabicFormsB(cp);
  if (cp == 0xFDF2) return '\u0627\u0644\u0644\u0647';

  // Hebrew points and cantillation.
  if (_inRange(cp, 0x0591, 0x05BD) ||
      cp == 0x05BF ||
      cp == 0x05C1 ||
      cp == 0x05C2 ||
      cp == 0x05C4 ||
      cp == 0x05C5 ||
      cp == 0x05C7) {
    return '';
  }
  // Maqaf and dashes.
  if (cp == 0x05BE || _inRange(cp, 0x2010, 0x2015) || cp == 0x2212) return '-';
  // Geresh, gershayim and curly quotes.
  if (cp == 0x05F3 ||
      cp == 0x2018 ||
      cp == 0x2019 ||
      cp == 0x201A ||
      cp == 0x2032 ||
      cp == 0x02BC) {
    return "'";
  }
  if (cp == 0x05F4 ||
      cp == 0x201C ||
      cp == 0x201D ||
      cp == 0x201E ||
      cp == 0x00AB ||
      cp == 0x00BB) {
    return '"';
  }

  // Arabic: tashkeel and the dagger alef, tatweel.
  if (_inRange(cp, 0x064B, 0x065F) || cp == 0x0670 || cp == 0x0640) return '';
  // Arabic alef variants and alef maksura.
  if (cp == 0x0622 || cp == 0x0623 || cp == 0x0625) return '\u0627';
  if (cp == 0x0649) return '\u064A';
  // Arabic punctuation and separators.
  if (cp == 0x060C) return ',';
  if (cp == 0x061B) return ';';
  if (cp == 0x061F) return '?';
  if (cp == 0x066A) return '%';
  if (cp == 0x066B) return '.';
  if (cp == 0x066C) return ',';
  // Digits: Arabic-Indic and Extended Arabic-Indic.
  if (_inRange(cp, 0x0660, 0x0669)) {
    return String.fromCharCode(0x30 + cp - 0x0660);
  }
  if (_inRange(cp, 0x06F0, 0x06F9)) {
    return String.fromCharCode(0x30 + cp - 0x06F0);
  }

  return String.fromCharCode(cp);
}

bool _isSpace(int cp) =>
    cp == 0x85 ||
    cp == 0xA0 ||
    cp == 0x1680 ||
    _inRange(cp, 0x2000, 0x200A) ||
    cp == 0x2028 ||
    cp == 0x2029 ||
    cp == 0x202F ||
    cp == 0x205F ||
    cp == 0x3000;

bool _isInvisible(int cp) =>
    cp == 0x00AD ||
    cp == 0x034F ||
    cp == 0x061C ||
    cp == 0x180E ||
    _inRange(cp, 0x200B, 0x200F) ||
    _inRange(cp, 0x202A, 0x202E) ||
    cp == 0x2060 ||
    _inRange(cp, 0x2061, 0x2064) ||
    _inRange(cp, 0x2066, 0x206F) ||
    _inRange(cp, 0xFE00, 0xFE0F) ||
    cp == 0xFEFF ||
    _inRange(cp, 0xFFF9, 0xFFFB) ||
    _inRange(cp, 0xE0000, 0xE007F) ||
    _inRange(cp, 0xE0100, 0xE01EF);

const List<String> _latinLigatures = [
  'ff',
  'fi',
  'fl',
  'ffi',
  'ffl',
  'st',
  'st',
];

// Hebrew presentation forms, folded to base letters (points are removed).
const Map<int, String> _hebrewPresentation = {
  0xFB1D: '\u05D9',
  0xFB1F: '\u05F2',
  0xFB20: '\u05E2',
  0xFB21: '\u05D0',
  0xFB22: '\u05D3',
  0xFB23: '\u05D4',
  0xFB24: '\u05DB',
  0xFB25: '\u05DC',
  0xFB26: '\u05DD',
  0xFB27: '\u05E8',
  0xFB28: '\u05EA',
  0xFB29: '+',
  0xFB2A: '\u05E9',
  0xFB2B: '\u05E9',
  0xFB2C: '\u05E9',
  0xFB2D: '\u05E9',
  0xFB2E: '\u05D0',
  0xFB2F: '\u05D0',
  0xFB30: '\u05D0',
  0xFB31: '\u05D1',
  0xFB32: '\u05D2',
  0xFB33: '\u05D3',
  0xFB34: '\u05D4',
  0xFB35: '\u05D5',
  0xFB36: '\u05D6',
  0xFB38: '\u05D8',
  0xFB39: '\u05D9',
  0xFB3A: '\u05DA',
  0xFB3B: '\u05DB',
  0xFB3C: '\u05DC',
  0xFB3E: '\u05DE',
  0xFB40: '\u05E0',
  0xFB41: '\u05E1',
  0xFB43: '\u05E3',
  0xFB44: '\u05E4',
  0xFB46: '\u05E6',
  0xFB47: '\u05E7',
  0xFB48: '\u05E8',
  0xFB49: '\u05E9',
  0xFB4A: '\u05EA',
  0xFB4B: '\u05D5',
  0xFB4C: '\u05D1',
  0xFB4D: '\u05DB',
  0xFB4E: '\u05E4',
  0xFB4F: '\u05D0\u05DC',
};

// Arabic presentation forms B: (first, last, base letter, already folded).
const List<(int, int, String)> _arabicBlocks = [
  (0xFE80, 0xFE80, '\u0621'),
  (0xFE81, 0xFE84, '\u0627'), // alef madda / hamza above -> alef
  (0xFE85, 0xFE86, '\u0624'),
  (0xFE87, 0xFE88, '\u0627'), // alef hamza below -> alef
  (0xFE89, 0xFE8C, '\u0626'),
  (0xFE8D, 0xFE8E, '\u0627'),
  (0xFE8F, 0xFE92, '\u0628'),
  (0xFE93, 0xFE94, '\u0629'),
  (0xFE95, 0xFE98, '\u062A'),
  (0xFE99, 0xFE9C, '\u062B'),
  (0xFE9D, 0xFEA0, '\u062C'),
  (0xFEA1, 0xFEA4, '\u062D'),
  (0xFEA5, 0xFEA8, '\u062E'),
  (0xFEA9, 0xFEAA, '\u062F'),
  (0xFEAB, 0xFEAC, '\u0630'),
  (0xFEAD, 0xFEAE, '\u0631'),
  (0xFEAF, 0xFEB0, '\u0632'),
  (0xFEB1, 0xFEB4, '\u0633'),
  (0xFEB5, 0xFEB8, '\u0634'),
  (0xFEB9, 0xFEBC, '\u0635'),
  (0xFEBD, 0xFEC0, '\u0636'),
  (0xFEC1, 0xFEC4, '\u0637'),
  (0xFEC5, 0xFEC8, '\u0638'),
  (0xFEC9, 0xFECC, '\u0639'),
  (0xFECD, 0xFED0, '\u063A'),
  (0xFED1, 0xFED4, '\u0641'),
  (0xFED5, 0xFED8, '\u0642'),
  (0xFED9, 0xFEDC, '\u0643'),
  (0xFEDD, 0xFEE0, '\u0644'),
  (0xFEE1, 0xFEE4, '\u0645'),
  (0xFEE5, 0xFEE8, '\u0646'),
  (0xFEE9, 0xFEEC, '\u0647'),
  (0xFEED, 0xFEEE, '\u0648'),
  (0xFEEF, 0xFEF0, '\u064A'), // alef maksura -> yeh
  (0xFEF1, 0xFEF4, '\u064A'),
  (0xFEF5, 0xFEFC, '\u0644\u0627'), // lam-alef ligatures, folded
];

String _arabicFormsB(int cp) {
  // FE70..FE7F are vowel marks: removed with the other tashkeel.
  if (cp < 0xFE80) return '';
  for (final (lo, hi, base) in _arabicBlocks) {
    if (cp >= lo && cp <= hi) return base;
  }
  return '';
}
