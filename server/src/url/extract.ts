// Finding the URLs in a message written in Hebrew, Arabic, English, or all
// three at once.
//
// DESIGN RULES
// ------------
//  1. **Nothing URL-shaped is silently dropped.** A candidate that no parser
//     accepts, or that uses `javascript:`, still comes out of here and becomes
//     evidence downstream. The one thing that is dropped is ordinary prose
//     that merely contains a dot, and the test corpus pins that boundary.
//  2. **A scheme is not required.** Israeli SMS phishing routinely writes
//     `bit.ly/xyz` or `israelpost-delivery.com/pay` with no `https://`. The
//     shipped client's scheme-prefixed regex misses every one of those. The
//     false-positive risk that creates is controlled by requiring the trailing
//     label to be a real public suffix, which the vendored list can answer
//     offline — so `ver.2.0`, `ת.ד.` and `15/03/2026` are not URLs, while
//     `bit.ly/xyz` is.
//  3. **Right-to-left text is the normal case, not an edge case.** Bidi
//     control characters are recorded, never quietly stripped: they are how a
//     host is made to read backwards on screen.

/// Upper bound on URLs examined in one message. A message with more than this
/// is not analysed further; the limit surfaces as evidence rather than as a
/// silent truncation.
export const MAX_URLS_PER_MESSAGE = 20;

/// Bidirectional control characters. None of these has a legitimate role
/// inside a link that is sent to a person.
const BIDI_CONTROLS = /[‎‏؜‪-‮⁦-⁩]/u;

/// Schemes written without `//` that must still be surfaced rather than
/// ignored. Deliberately a short allowlist: matching `word:` in general would
/// turn every colon in prose into a candidate.
const BARE_SCHEMES = /\b(javascript|data|mailto|tel|file|vbscript):[^\s<>"'`]+/giu;

/// `scheme://rest`, for any scheme — http and https are handled downstream;
/// everything else becomes an `unsupported_scheme` limitation.
const SCHEME_URL = /\b[a-z][a-z0-9+.\-]*:\/\/[^\s<>"'`]+/giu;

/// A hostname with at least one dot, optional port, optional path. The
/// lookbehind keeps the domain part of `user@example.com`, and anything
/// already inside a matched URL, from starting a new candidate.
const SCHEMELESS_URL =
  /(?<![\p{L}\p{N}@._\-/])(?:[\p{L}\p{N}](?:[\p{L}\p{N}\-]*[\p{L}\p{N}])?\.)+[\p{L}]{2,}(?::\d{1,5})?(?:\/[^\s<>"'`]*)?/giu;

/// Characters that commonly sit after a URL in prose and are not part of it.
/// Includes the Hebrew gershayim/geresh and RTL-friendly quotation marks.
const TRAILING_NOISE = new Set([
  ...'.,;:!?)]}>"\'',
  '»', // »
  '«', // «
  '׳', // ׳
  '״', // ״
  '‎',
  '‏',
  '؜',
  '‬',
  '⁩',
]);

/// One URL-shaped string found in a message.
export interface UrlCandidate {
  /// Position in the message, 0-based, in reading order of discovery.
  readonly index: number;
  /// The candidate as it will be handed to the parser.
  readonly text: string;
  /// Whether the message actually carried a scheme, or one was assumed.
  readonly hadExplicitScheme: boolean;
  /// Whether the original text carried bidirectional control characters.
  readonly containsBidiControls: boolean;
  /// The host region exactly as written in the message, before any
  /// canonicalisation — this is the only place the original Unicode spelling
  /// survives, and script analysis needs it.
  readonly rawHostRegion: string;
}

export interface ExtractionResult {
  readonly candidates: readonly UrlCandidate[];
  /// True when the message held more URLs than [MAX_URLS_PER_MESSAGE].
  readonly truncated: boolean;
}

/// Finds every URL-shaped string in [text].
export function extractCandidates(text: string): ExtractionResult {
  const found: UrlCandidate[] = [];
  const seen = new Set<string>();
  // Regions already claimed by an earlier, stricter pattern. The looser
  // bare-hostname pass skips them, so the host inside `https://bank.co.il/x`
  // cannot also match as a bare hostname.
  //
  // Tracked as ranges rather than by blanking a copy of the text: blanking
  // meant `split('')`/`join('')` per pass, which allocated one string per
  // character of the message and dominated the cost on long Hebrew messages.
  // Measured in workerd: 4,500 characters of Hebrew prose fell from 1.65 ms
  // to 0.12 ms per call, and the 5,000-character worst case from 1.17 ms to
  // 0.72 ms.
  const claimed: Array<readonly [number, number]> = [];

  for (const pattern of [SCHEME_URL, BARE_SCHEMES]) {
    collect(text, pattern, true, found, seen, claimed);
  }
  collect(text, SCHEMELESS_URL, false, found, seen, claimed);

  return {
    candidates: found.slice(0, MAX_URLS_PER_MESSAGE),
    truncated: found.length > MAX_URLS_PER_MESSAGE,
  };
}

function collect(
  text: string,
  pattern: RegExp,
  hadExplicitScheme: boolean,
  found: UrlCandidate[],
  seen: Set<string>,
  claimed: Array<readonly [number, number]>,
): void {
  pattern.lastIndex = 0;

  for (const match of text.matchAll(pattern)) {
    const start = match.index;
    const raw = match[0];
    const end = start + raw.length;
    if (claimed.some(([from, to]) => start < to && end > from)) {
      continue;
    }
    claimed.push([start, end]);

    const trimmed = trimTrailingNoise(raw);
    if (trimmed === '') {
      continue;
    }
    const withScheme = hadExplicitScheme ? trimmed : `https://${trimmed}`;
    const key = withScheme.toLowerCase();
    if (seen.has(key)) {
      continue;
    }
    seen.add(key);

    found.push({
      index: found.length,
      text: withScheme,
      hadExplicitScheme,
      containsBidiControls: BIDI_CONTROLS.test(raw),
      rawHostRegion: hostRegionOf(trimmed, hadExplicitScheme),
    });
  }
}

function trimTrailingNoise(raw: string): string {
  let end = raw.length;
  while (end > 0) {
    const ch = raw[end - 1];
    if (ch === undefined || !TRAILING_NOISE.has(ch)) {
      break;
    }
    end -= 1;
  }
  return raw.slice(0, end);
}

/// The authority portion as the message spelled it, with userinfo and port
/// removed. Used only for Unicode script analysis, which must see the
/// original characters rather than their punycode form.
function hostRegionOf(candidate: string, hadExplicitScheme: boolean): string {
  let rest = candidate;
  if (hadExplicitScheme) {
    const schemeEnd = rest.indexOf('://');
    rest = schemeEnd === -1 ? '' : rest.slice(schemeEnd + 3);
  }
  for (const separator of ['/', '?', '#']) {
    const at = rest.indexOf(separator);
    if (at !== -1) {
      rest = rest.slice(0, at);
    }
  }
  const lastAt = rest.lastIndexOf('@');
  if (lastAt !== -1) {
    rest = rest.slice(lastAt + 1);
  }
  const colon = rest.lastIndexOf(':');
  if (colon !== -1 && /^\d+$/.test(rest.slice(colon + 1))) {
    rest = rest.slice(0, colon);
  }
  return rest;
}

/// Whether [value] carries bidirectional control characters.
export function hasBidiControls(value: string): boolean {
  return BIDI_CONTROLS.test(value);
}
