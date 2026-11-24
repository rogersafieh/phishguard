// The UTS #39 confusable skeleton: a canonical form in which two strings that
// LOOK the same become byte-identical.
//
// WHY THIS, AND WHY IT IS DIFFERENT FROM M1's SCRIPT MIXING
// ---------------------------------------------------------
// M1's `script.ts` catches one label written in two writing systems
// (`раypal` — Cyrillic `р`/`а` inside a Latin word). That is purely
// structural: it needs nothing to compare against, which is why it shipped in
// M1. But it is blind by construction to a homograph written **entirely** in
// one script: `аррӏе.com` is 100% Cyrillic, so no mixing occurs and nothing
// fires. Catching that requires knowing what the attacker is imitating, which
// means comparing against a registry — M2.
//
// WHAT THE SKELETON DOES
// ----------------------
// Unicode publishes, for each confusable character, the "prototype" it is
// confusable with. Mapping every character to its prototype collapses whole
// families of look-alikes onto one spelling:
//
//     аррӏе  (Cyrillic а р р ӏ е)  →  apple
//     apple  (Latin)               →  apple        → equal, so confusable
//
// A consequence worth stating, because it closes a case that looks like it
// needs fuzzy matching: the table maps `m` (U+006D) to the SEQUENCE `rn`
// (U+0072 U+006E), because `rn` and `m` are visually confusable at small
// sizes. So:
//
//     bankleumi   →  bankleurni
//     bankleurni  →  bankleurni   → equal, so confusable
//
// The `rn`/`m` substitution trick therefore falls out of exact skeleton
// equality. It needs no edit-distance threshold and no digraph table of our
// own, which matters because distance-based matching is overwhelmingly false
// positives (specs/003-url-verification/research-m2.md §2.2).
//
// WHAT IT DOES NOT DO
// -------------------
// Skeleton equality says two strings look alike. It says NOTHING about intent,
// ownership or safety. `bankleumi` and `bankleurni` have equal skeletons; so
// would two unrelated companies that happen to look alike. Every use of this
// module is gated by the guards in `brand.ts`.
//
// Zero network, zero I/O: a pure function of its input and the vendored table.

import {
  CONFUSABLES_TABLE,
  CONFUSABLES_VERSION,
} from './data/unicode/confusables_map.ts';

export { CONFUSABLES_VERSION };

/// source code point → prototype sequence. Built once, at module load.
const PROTOTYPE = buildMap();

function buildMap(): ReadonlyMap<string, string> {
  const map = new Map<string, string>();
  for (const line of CONFUSABLES_TABLE.split('\n')) {
    if (line === '') {
      continue;
    }
    // `<source hex> <target hex>...` — the build step guarantees the source
    // side is exactly one code point and that only hex digits and spaces
    // appear, so this parse cannot be defeated by the data.
    const parts = line.split(' ');
    const source = String.fromCodePoint(Number.parseInt(parts[0] ?? '0', 16));
    let target = '';
    for (let i = 1; i < parts.length; i += 1) {
      target += String.fromCodePoint(Number.parseInt(parts[i] ?? '0', 16));
    }
    map.set(source, target);
  }
  return map;
}

/// Characters with no canonical decomposition, for which NFD is the identity.
///
/// Skipping `normalize()` on these is not an approximation: no ASCII
/// character has a canonical decomposition, so NFD(ascii) === ascii by
/// definition. It matters because `normalize()` dominated the cost — most
/// hostnames are pure ASCII, and the transform calls it twice per label.
/// Measured in workerd, this and the sibling optimisation in `brand.ts` took
/// the 25-URL worst case from 2.43 ms to well under half that.
const ASCII_ONLY = /^[\u0000-\u007F]*$/;

/// The UTS #39 skeleton of [value].
///
/// Per UTS #39 §4: decompose to NFD, map each character to its prototype,
/// then reapply NFD. One mapping pass is sufficient because the published
/// table is already transitively closed — every target is itself a prototype.
export function skeleton(value: string): string {
  const decomposed = ASCII_ONLY.test(value) ? value : value.normalize('NFD');
  let mapped = '';
  // Iterating the string directly walks code points, not UTF-16 units, so
  // astral characters (mathematical alphanumerics, which are heavily
  // represented in the table) are handled correctly.
  for (const character of decomposed) {
    mapped += PROTOTYPE.get(character) ?? character;
  }
  return ASCII_ONLY.test(mapped) ? mapped : mapped.normalize('NFD');
}

/// Whether [a] and [b] are confusable: visually equal after skeletonisation,
/// while not being the same string to begin with.
///
/// The second condition matters. Two identical strings are trivially
/// skeleton-equal, and reporting that as a "confusable" finding would make
/// every brand's own domain look like an imitation of itself.
export function areConfusable(a: string, b: string): boolean {
  return a !== b && skeleton(a) === skeleton(b);
}

/// Number of mappings loaded, for the integrity test.
export function prototypeCount(): number {
  return PROTOTYPE.size;
}
