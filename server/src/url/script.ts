// Which writing systems a hostname label is written in.
//
// WHY ONLY *MIXED* SCRIPTS COUNT
// ------------------------------
// A domain written entirely in Hebrew, Arabic, Cyrillic or Latin is a normal
// domain. Treating non-Latin names as suspicious would be both wrong and
// hostile to the people this product is for — `ישראל.ישראל` is not an attack.
//
// What is abnormal is ONE label written in TWO systems: `раypal.com`, where
// `р` and `а` are Cyrillic and the rest is Latin. There is no honest reason to
// spell a single word that way, and the visual result is indistinguishable
// from the real name. That is the signal, and it is purely structural — it
// needs no list of brands, which is why it can ship in M1.
//
// This is a deliberately conservative subset of UTS #39: it detects script
// mixing, not full confusable-skeleton equivalence. Skeleton matching needs
// something to compare against, which arrives with the brand registry.

/// Scripts worth distinguishing. Digits, hyphens and punctuation are
/// `Common`/`Inherited` and belong to no script, so they never trigger mixing.
const SCRIPTS: ReadonlyArray<readonly [string, RegExp]> = [
  ['Latin', /\p{Script=Latin}/u],
  ['Cyrillic', /\p{Script=Cyrillic}/u],
  ['Greek', /\p{Script=Greek}/u],
  ['Hebrew', /\p{Script=Hebrew}/u],
  ['Arabic', /\p{Script=Arabic}/u],
  ['Armenian', /\p{Script=Armenian}/u],
  ['Georgian', /\p{Script=Georgian}/u],
  ['Han', /\p{Script=Han}/u],
  ['Hiragana', /\p{Script=Hiragana}/u],
  ['Katakana', /\p{Script=Katakana}/u],
  ['Hangul', /\p{Script=Hangul}/u],
  ['Devanagari', /\p{Script=Devanagari}/u],
  ['Thai', /\p{Script=Thai}/u],
];

/// The distinct scripts present in [label], in table order.
export function scriptsOf(label: string): readonly string[] {
  const present: string[] = [];
  for (const [name, test] of SCRIPTS) {
    if (test.test(label)) {
      present.push(name);
    }
  }
  return present;
}

/// Labels of [host] that mix two or more writing systems.
///
/// [host] must be the host exactly as the message spelled it — the punycode
/// form has already lost the information this needs.
export function mixedScriptLabels(
  host: string,
): ReadonlyArray<{ readonly label: string; readonly scripts: readonly string[] }> {
  const mixed: Array<{ label: string; scripts: readonly string[] }> = [];
  for (const label of host.split('.')) {
    if (label === '') {
      continue;
    }
    const scripts = scriptsOf(label);
    if (scripts.length > 1) {
      mixed.push({ label, scripts });
    }
  }
  return mixed;
}

/// Whether [value] contains any character outside ASCII.
export function hasNonAscii(value: string): boolean {
  // eslint-disable-next-line no-control-regex
  return /[^\u0000-\u007f]/u.test(value);
}
