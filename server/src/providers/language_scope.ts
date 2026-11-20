// T102 helper: Unicode script-aware safety net for the FR-016 language-scope
// limitation. Pure and runtime-agnostic (unit-tested exhaustively by T112).
//
// It answers one narrow question: does this message contain enough letters from
// scripts we do NOT classify that we should refuse to state a confident verdict?
// It deliberately does NOT identify the language and never names it — we only
// ever say "clearly outside the supported scope".
//
// Rule (both conditions must hold, per tasks.md T102):
//   unsupported >= 5  AND  unsupported / scriptable >= 0.15
// The absolute floor stops a tiny foreign fragment from tripping it; the
// percentage stops a long Hebrew/English message with a few stray letters.
//
// Only letters and combining marks (\p{L}, \p{M}) are counted at all, so
// digits, punctuation, whitespace, emoji, symbols and URL characters can never
// trigger it — `"$$$ 1234 !!! 👀"` has zero scriptable code points.

/// Minimum number of unsupported letters before the net can fire.
export const UNSUPPORTED_ABSOLUTE_FLOOR = 5;
/// Minimum share of scriptable letters that must be unsupported.
export const UNSUPPORTED_RATIO_THRESHOLD = 0.15;

// A letter or combining mark in any script — the denominator.
const SCRIPTABLE_RE = /[\p{L}\p{M}]/u;
// Scripts we classify, plus Common/Inherited (shared punctuation, digits and
// the combining marks that sit on Hebrew/Latin letters, e.g. nikud).
const SUPPORTED_SCRIPT_RE =
  /[\p{Script=Hebrew}\p{Script=Latin}\p{Script=Common}\p{Script=Inherited}]/u;

export interface LanguageScopeResult {
  /// True when the limitation must be surfaced and the level forced to unknown.
  shouldOverrideToUnknown: boolean;
  /// Letters/marks whose script is outside the supported set.
  unsupportedCount: number;
  /// All letters/marks, in any script (the ratio denominator).
  scriptableCount: number;
}

/// Evaluates the server-side safety net over [text].
export function evaluateLanguageScope(text: string): LanguageScopeResult {
  let scriptableCount = 0;
  let unsupportedCount = 0;

  // Iterate by code point (not UTF-16 unit) so astral characters count once.
  for (const character of text) {
    if (!SCRIPTABLE_RE.test(character)) {
      continue;
    }
    scriptableCount += 1;
    if (!SUPPORTED_SCRIPT_RE.test(character)) {
      unsupportedCount += 1;
    }
  }

  // 0 scriptable code points => 0 unsupported, never a trigger (not 0/0).
  const ratio = scriptableCount === 0 ? 0 : unsupportedCount / scriptableCount;
  const shouldOverrideToUnknown =
    unsupportedCount >= UNSUPPORTED_ABSOLUTE_FLOOR &&
    ratio >= UNSUPPORTED_RATIO_THRESHOLD;

  return { shouldOverrideToUnknown, unsupportedCount, scriptableCount };
}
