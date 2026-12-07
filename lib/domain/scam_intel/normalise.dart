/// Feature 006 (FR-26): the one normalisation pipeline, for rules and input.
///
/// Applied to a COPY used only for matching; displayed text is never altered
/// (NFR-14). Pure: no I/O, no network, no storage.
///
/// Compatibility folding is STANDARD Unicode NFKC, and case folding is full
/// Unicode case folding, both from tables generated from the Unicode
/// Character Database (T651; `unicode_normalisation.dart`). The steps that
/// are this project's own (plan §3 steps 2 to 7: invisible characters,
/// punctuation, Hebrew points, Arabic letters, digits, whitespace) are listed
/// rules, not normalisation mappings. Cross-script confusables are
/// deliberately NOT folded (plan §3 step 8): lookalike detection is
/// FR-24's job.
library;

import 'package:phishguard/domain/scam_intel/unicode_normalisation.dart';

/// The longest input examined, in UTF-16 code units. A longer message is
/// truncated by the caller and a coverage limitation says so.
const int maxInputCodeUnits = 20000;

const int _space = 0x20;
const int _lineFeed = 0x0A;
const int _combiningDotAbove = 0x0307;

/// Returns [input] normalised for matching: invisible and format characters
/// removed, NFKC, the Hebrew, Arabic, punctuation and digit folds, full case
/// folding, with whitespace collapsed and trimmed.
///
/// With [keepLineBreaks] a run of line terminators is kept as ONE line feed
/// (instead of being folded into a space). Only the clause logic uses that
/// form, so a line break can end a clause; phrase matching elsewhere never
/// sees it.
String normaliseForMatching(String input, {bool keepLineBreaks = false}) {
  // Step 2 first, so an invisible character between a letter and its mark
  // can neither block composition nor split a word.
  final visible = <int>[];
  for (final cp in input.runes) {
    if (keepLineBreaks && _isLineBreak(cp)) {
      visible.add(_lineFeed);
    } else if (_isWhitespace(cp)) {
      visible.add(_space);
    } else if (!_isRemoved(cp) && !_isTashkeelForm(cp)) {
      visible.add(cp);
    }
  }

  // Step 1: standard NFKC.
  final compatible = nfkc(visible);

  // Steps 3 to 6: the project's own folds, on the NFKC text.
  final folded = <int>[];
  for (final cp in compatible) {
    _fold(cp, folded);
  }

  // Step 7: full case folding. A dotted capital I folds to i + U+0307, which
  // is an invisible mark here, so a dot above that composes with nothing is
  // removed; NFKC again so the result is closed under normalisation.
  final cased = nfkc(
    caseFold(folded).where((cp) => cp != _combiningDotAbove),
  );

  // Whitespace: runs collapse to one space (or one line feed), ends trimmed.
  final out = StringBuffer();
  var pendingSpace = false;
  var pendingBreak = false;
  var wroteAny = false;
  for (final cp in cased) {
    if (cp == _lineFeed) {
      pendingBreak = wroteAny;
    } else if (cp == _space || _isWhitespace(cp)) {
      pendingSpace = wroteAny;
    } else {
      if (pendingBreak) {
        out.writeCharCode(_lineFeed);
      } else if (pendingSpace) {
        out.writeCharCode(_space);
      }
      pendingSpace = false;
      pendingBreak = false;
      out.writeCharCode(cp);
      wroteAny = true;
    }
  }
  return out.toString();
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

/// ASCII and Unicode whitespace, folded to one space.
bool _isWhitespace(int cp) =>
    cp == 0x20 ||
    _inRange(cp, 0x09, 0x0D) ||
    cp == 0x85 ||
    cp == 0xA0 ||
    cp == 0x1680 ||
    _inRange(cp, 0x2000, 0x200A) ||
    cp == 0x2028 ||
    cp == 0x2029 ||
    cp == 0x202F ||
    cp == 0x205F ||
    cp == 0x3000;

/// Plan §3 step 2: control, format and invisible characters, and unpaired
/// surrogates (which cannot be encoded), are removed.
bool _isRemoved(int cp) =>
    cp < 0x20 ||
    cp == 0x7F ||
    _inRange(cp, 0xD800, 0xDFFF) ||
    cp == 0x00AD ||
    cp == 0x034F ||
    cp == 0x061C ||
    cp == 0x180E ||
    _inRange(cp, 0x200B, 0x200F) ||
    _inRange(cp, 0x202A, 0x202E) ||
    _inRange(cp, 0x2060, 0x2064) ||
    _inRange(cp, 0x2066, 0x206F) ||
    _inRange(cp, 0xFE00, 0xFE0F) ||
    cp == 0xFEFF ||
    _inRange(cp, 0xFFF9, 0xFFFB) ||
    _inRange(cp, 0xE0000, 0xE007F) ||
    _inRange(cp, 0xE0100, 0xE01EF);

/// Plan §3 step 5: the spacing presentation forms of tashkeel (U+FE70 to
/// U+FE7F) are tashkeel too, removed before NFKC, which would otherwise turn
/// each into a space and a mark and so split the word it was inserted into.
bool _isTashkeelForm(int cp) => _inRange(cp, 0xFE70, 0xFE7F);

/// Plan §3 steps 3 to 6, applied to NFKC text: appends the folded form
/// of [cp] (possibly nothing) to [out].
void _fold(int cp, List<int> out) {
  // Step 4: Hebrew points and cantillation are removed; final letters kept.
  if (_inRange(cp, 0x0591, 0x05BD) ||
      cp == 0x05BF ||
      cp == 0x05C1 ||
      cp == 0x05C2 ||
      cp == 0x05C4 ||
      cp == 0x05C5 ||
      cp == 0x05C7) {
    return;
  }
  // Step 5: Arabic tashkeel, the dagger alef and tatweel are removed.
  if (_inRange(cp, 0x064B, 0x065F) || cp == 0x0670 || cp == 0x0640) return;
  out.add(switch (cp) {
    // Step 3: maqaf and dashes.
    0x05BE || 0x2212 => 0x2D,
    _ when _inRange(cp, 0x2010, 0x2015) => 0x2D,
    // Step 3: geresh, gershayim and quotation marks.
    0x05F3 || 0x2018 || 0x2019 || 0x201A || 0x2032 || 0x02BC => 0x27,
    0x05F4 || 0x201C || 0x201D || 0x201E || 0x00AB || 0x00BB => 0x22,
    // Step 5: alef variants and alef maksura (ta marbuta is kept).
    0x0622 || 0x0623 || 0x0625 => 0x0627,
    0x0649 => 0x064A,
    // Step 3: Arabic punctuation and separators.
    0x060C || 0x066C => 0x2C,
    0x061B => 0x3B,
    0x061F => 0x3F,
    0x066A => 0x25,
    0x066B => 0x2E,
    // Step 6: Arabic-Indic and Extended Arabic-Indic digits.
    _ when _inRange(cp, 0x0660, 0x0669) => 0x30 + cp - 0x0660,
    _ when _inRange(cp, 0x06F0, 0x06F9) => 0x30 + cp - 0x06F0,
    _ => cp,
  });
}
