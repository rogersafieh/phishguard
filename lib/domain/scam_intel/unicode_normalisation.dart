/// Feature 006 (FR-26, T651): standards-compliant Unicode normalisation.
///
/// Implements the four normalisation forms of Unicode Standard Annex #15
/// (NFD, NFC, NFKD, NFKC) and full case folding, over tables generated from
/// the Unicode Character Database by tool/scam_intel/generate_unicode_tables.py
/// (`unicode_data.g.dart`). No mapping is written by hand: the only constants
/// here are the algorithmic Hangul ones defined in UAX #15 section 16.
///
/// Conformance is tested against vectors computed by an independent
/// implementation (CPython's `unicodedata.normalize`) for every code point
/// that any form changes, and for seeded random sequences that exercise
/// canonical ordering, blocking and composition.
///
/// Pure and linear: no I/O; canonical ordering of a long run of combining
/// marks uses a stable counting sort, so no input is quadratic.
library;

import 'package:phishguard/domain/scam_intel/unicode_data.g.dart' as ucd;

/// The Unicode version of the generated tables.
const String unicodeVersion = ucd.unicodeDataVersion;

/// Canonical decomposition (NFD) of [codePoints].
List<int> nfd(Iterable<int> codePoints) =>
    _decompose(codePoints, compatibility: false);

/// Canonical decomposition followed by canonical composition (NFC).
List<int> nfc(Iterable<int> codePoints) =>
    _compose(_decompose(codePoints, compatibility: false));

/// Compatibility decomposition (NFKD) of [codePoints].
List<int> nfkd(Iterable<int> codePoints) =>
    _decompose(codePoints, compatibility: true);

/// Compatibility decomposition followed by canonical composition (NFKC).
List<int> nfkc(Iterable<int> codePoints) =>
    _compose(_decompose(codePoints, compatibility: true));

/// Full case folding (CaseFolding.txt statuses C and F) of [codePoints].
/// The result may not be normalised; callers normalise it again.
List<int> caseFold(Iterable<int> codePoints) {
  final fold = _tables.caseFold;
  final out = <int>[];
  for (final cp in codePoints) {
    final m = fold[cp];
    if (m == null) {
      out.add(cp);
    } else {
      out.addAll(m);
    }
  }
  return out;
}

/// The canonical combining class of [codePoint] (0 for a starter).
int combiningClass(int codePoint) => _tables.ccc[codePoint] ?? 0;

/// The number of entries parsed from each generated table, in the order
/// decompositions, composition exclusions, combining code points, case
/// folds. A test compares them with the counts the generator recorded.
(int, int, int, int) parsedTableSizes() {
  final t = _tables;
  return (t.decompositionCount, t.exclusions, t.ccc.length, t.caseFold.length);
}

// Hangul (UAX #15 section 16).
const int _sBase = 0xAC00;
const int _lBase = 0x1100;
const int _vBase = 0x1161;
const int _tBase = 0x11A7;
const int _lCount = 19;
const int _vCount = 21;
const int _tCount = 28;
const int _nCount = _vCount * _tCount;
const int _sCount = _lCount * _nCount;

final class _Tables {
  _Tables(
    this.canonical,
    this.compatibility,
    this.ccc,
    this.pairs,
    this.caseFold,
    this.decompositionCount,
    this.exclusions,
  );

  /// Full (recursively applied) canonical decompositions.
  final Map<int, List<int>> canonical;

  /// Full compatibility decompositions (canonical and compatibility mappings).
  final Map<int, List<int>> compatibility;

  final Map<int, int> ccc;

  /// Primary composites, keyed by `first << 21 | second`.
  final Map<int, int> pairs;

  final Map<int, List<int>> caseFold;

  final int decompositionCount;
  final int exclusions;
}

// A top-level final is initialised on first use, once per isolate.
final _Tables _tables = _parse();

List<int> _hexList(String s) => [
  for (final h in s.split(' '))
    if (h.isNotEmpty) int.parse(h, radix: 16),
];

Iterable<String> _entries(String data) =>
    data.split(';').where((e) => e.isNotEmpty);

_Tables _parse() {
  final raw = <int, (bool, List<int>)>{};
  for (final e in _entries(ucd.decompositionData)) {
    final i = e.indexOf(RegExp('[=~]'));
    raw[int.parse(e.substring(0, i), radix: 16)] = (
      e[i] == '~',
      _hexList(e.substring(i + 1)),
    );
  }

  final excluded = <int>{};
  for (final e in _entries(ucd.compositionExclusionData)) {
    final dash = e.indexOf('-');
    if (dash < 0) {
      excluded.add(int.parse(e, radix: 16));
    } else {
      final lo = int.parse(e.substring(0, dash), radix: 16);
      final hi = int.parse(e.substring(dash + 1), radix: 16);
      for (var cp = lo; cp <= hi; cp++) {
        excluded.add(cp);
      }
    }
  }

  final ccc = <int, int>{};
  for (final e in _entries(ucd.combiningClassData)) {
    final colon = e.indexOf(':');
    final range = e.substring(0, colon);
    final cls = int.parse(e.substring(colon + 1));
    final dash = range.indexOf('-');
    final first = dash < 0 ? range : range.substring(0, dash);
    final lo = int.parse(first, radix: 16);
    final hi = dash < 0 ? lo : int.parse(range.substring(dash + 1), radix: 16);
    for (var cp = lo; cp <= hi; cp++) {
      ccc[cp] = cls;
    }
  }

  final fold = <int, List<int>>{};
  for (final e in _entries(ucd.caseFoldData)) {
    final colon = e.indexOf(':');
    fold[int.parse(e.substring(0, colon), radix: 16)] = _hexList(
      e.substring(colon + 1),
    );
  }

  List<int> expand(int cp, {required bool compatibility}) {
    final r = raw[cp];
    if (r == null || (r.$1 && !compatibility)) return [cp];
    return [
      for (final d in r.$2) ...expand(d, compatibility: compatibility),
    ];
  }

  final canonical = <int, List<int>>{};
  final compatibility = <int, List<int>>{};
  final pairs = <int, int>{};
  for (final MapEntry(key: cp, value: (isCompat, mapping)) in raw.entries) {
    compatibility[cp] = expand(cp, compatibility: true);
    if (isCompat) continue;
    canonical[cp] = expand(cp, compatibility: false);
    if (mapping.length == 2 && !excluded.contains(cp)) {
      pairs[mapping[0] << 21 | mapping[1]] = cp;
    }
  }

  return _Tables(
    canonical,
    compatibility,
    ccc,
    pairs,
    fold,
    raw.length,
    excluded.length,
  );
}

List<int> _decompose(Iterable<int> input, {required bool compatibility}) {
  final t = _tables;
  final map = compatibility ? t.compatibility : t.canonical;
  final out = <int>[];
  for (final cp in input) {
    final s = cp - _sBase;
    if (s >= 0 && s < _sCount) {
      out
        ..add(_lBase + s ~/ _nCount)
        ..add(_vBase + (s % _nCount) ~/ _tCount);
      final tIndex = s % _tCount;
      if (tIndex != 0) out.add(_tBase + tIndex);
      continue;
    }
    final d = map[cp];
    if (d == null) {
      out.add(cp);
    } else {
      out.addAll(d);
    }
  }
  _canonicalOrder(out, t.ccc);
  return out;
}

/// Sorts each maximal run of non-starters by combining class, stably.
void _canonicalOrder(List<int> s, Map<int, int> ccc) {
  var i = 0;
  while (i < s.length) {
    if ((ccc[s[i]] ?? 0) == 0) {
      i++;
      continue;
    }
    var j = i + 1;
    while (j < s.length && (ccc[s[j]] ?? 0) != 0) {
      j++;
    }
    if (j - i > 1) _sortRun(s, i, j, ccc);
    i = j;
  }
}

void _sortRun(List<int> s, int from, int to, Map<int, int> ccc) {
  if (to - from <= 16) {
    // Stable insertion sort: short runs are the norm.
    for (var i = from + 1; i < to; i++) {
      final cp = s[i];
      final c = ccc[cp]!;
      var j = i - 1;
      while (j >= from && ccc[s[j]]! > c) {
        s[j + 1] = s[j];
        j--;
      }
      s[j + 1] = cp;
    }
    return;
  }
  // Stable counting sort for long runs: linear in the run's length.
  final buckets = List<List<int>?>.filled(256, null);
  for (var i = from; i < to; i++) {
    (buckets[ccc[s[i]]!] ??= <int>[]).add(s[i]);
  }
  var k = from;
  for (final bucket in buckets) {
    if (bucket == null) continue;
    for (final cp in bucket) {
      s[k++] = cp;
    }
  }
}

int? _composePair(int first, int second, Map<int, int> pairs) {
  final l = first - _lBase;
  if (l >= 0 && l < _lCount) {
    final v = second - _vBase;
    if (v >= 0 && v < _vCount) return _sBase + (l * _vCount + v) * _tCount;
  }
  final s = first - _sBase;
  if (s >= 0 && s < _sCount && s % _tCount == 0) {
    final t = second - _tBase;
    if (t > 0 && t < _tCount) return first + t;
  }
  return pairs[first << 21 | second];
}

/// Canonical composition of a canonically ordered, decomposed sequence.
List<int> _compose(List<int> s) {
  final t = _tables;
  final out = <int>[];
  var starter = -1;
  // The class of the last character kept since the starter; 0 when the
  // starter is the last character kept.
  var lastClass = 0;
  for (final cp in s) {
    final cls = t.ccc[cp] ?? 0;
    if (starter >= 0) {
      final adjacent = out.length - 1 == starter;
      // Not blocked: nothing between, or everything between has a lower,
      // non-zero class (the sequence is canonically ordered).
      if (adjacent || (lastClass != 0 && lastClass < cls)) {
        final composite = _composePair(out[starter], cp, t.pairs);
        if (composite != null) {
          out[starter] = composite;
          continue;
        }
      }
    }
    out.add(cp);
    if (cls == 0) {
      starter = out.length - 1;
      lastClass = 0;
    } else {
      lastClass = cls;
    }
  }
  return out;
}
