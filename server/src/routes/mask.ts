// T117: the sanitisation policy for model-generated, human-readable report
// content.
//
// WHY A POLICY AND NOT A REGEX
// ----------------------------
// The default report view is meant to be screenshot-safe (FR-007): a user
// should be able to show it to someone without exposing their own secrets. But
// the report is written by a model that has just been shown the user's message,
// so it can quote a one-time code, a phone number or a card number into any
// human-readable field. Masking every digit would make the evidence useless —
// "the message demands payment by •••••••" tells nobody anything — so the
// policy has to separate identifiers from the dates and amounts that are the
// phishing evidence.
//
// THE POLICY, in order:
//   1. Card-like runs (13–19 digits, optionally grouped) are masked.
//   2. Phone-like runs (Israeli and international shapes) are masked.
//   3. Email local parts are masked, KEEPING the domain — a look-alike domain
//      is usually the evidence, the mailbox name never is.
//   4. Spans that are recognisably a date, a time, a percentage or a currency
//      amount are PROTECTED from step 5.
//   5. Every remaining run of >= MIN_CODE_DIGITS digits is masked.
//
// Steps 1–3 run before 4 so that digits already masked cannot be re-read as a
// date: without that ordering, "050-123-4567" matches a `dd-mm` date shape and
// a phone number would be protected rather than masked.
//
// Runs of 1–3 digits are never masked, which is what keeps "99 ₪", "3 ימים"
// and "24 שעות" readable without needing any rule at all. Grouped amounts such
// as "1,250.50" are likewise safe because each of their runs is short.
//
// MASKING IS LENGTH-PRESERVING. Every schema string has both a `min(1)` and a
// `max(...)` (risk_report.ts), so substituting one bullet per character keeps
// both bounds valid by construction and cannot turn a valid report invalid.
//
// LIMITATIONS (deliberate, documented):
//   - A bare four-digit year with no surrounding date punctuation ("עד 2026")
//     is masked. A four-digit run is far more likely to be a code than a lone
//     year in a phishing message, and masking fails safe. Written as part of a
//     date ("15/03/2026", "2026-03-15") it is protected.
//   - Order, invoice and reference numbers are masked. They are identifiers,
//     and we cannot tell them from a code.
//   - Hostnames are NOT masked (see sanitize.ts `normaliseHost`): digits are
//     legitimate in a domain, and mangling one would destroy the look-alike
//     signal the finding exists to report.
//   - Spelled-out digits ("nine nine eight") are not detected. Nothing here
//     attempts semantic analysis.
//   - The policy is applied to the model's output only. It is not a substitute
//     for the user's own redaction at the consent step (FR-004), which is what
//     keeps a secret out of the request in the first place.

/// The character substituted for a masked one.
export const MASK_CHAR = '•';

/// Shortest digit run treated as a possible code rather than a quantity.
export const MIN_CODE_DIGITS = 4;

// --- step 1-2: structural identifiers ---------------------------------------

/// 13–19 digits, optionally grouped in 4s by spaces or hyphens.
const CARD_RE = /\d{4}[\s-]?\d{4}[\s-]?\d{4}[\s-]?\d{1,7}/g;

/// Phone shapes, longest first so a fuller match wins.
const PHONE_RES: readonly RegExp[] = [
  // +972 50 123 4567 / +972-50-1234567
  /\+\d{1,3}[\s-]?\(?\d{1,4}\)?[\s-]?\d{3}[\s-]?\d{3,4}/g,
  // 050-123-4567 / 0501234567 / 03-1234567
  /0\d{1,2}[\s-]?\d{3}[\s-]?\d{4}/g,
];

/// `jane.doe@example.com` → local part masked, domain kept.
const EMAIL_RE = /([A-Za-z0-9._%+-])([A-Za-z0-9._%+-]*)(@[A-Za-z0-9.-]+)/g;

// --- step 4: protected spans -------------------------------------------------

const PROTECTED_RES: readonly RegExp[] = [
  // 2026-03-15 / 15/03/2026 / 15.3.26 / 15-03
  /\d{1,4}[./-]\d{1,2}(?:[./-]\d{1,4})?/g,
  // 14:30 / 09:05:12
  /\d{1,2}:\d{2}(?::\d{2})?/g,
  // 50% / 12.5 %
  /\d+(?:[.,]\d+)?\s?%/g,
  // ₪1250 / $49.99 / €1,250.50
  /[₪$€£]\s?\d[\d.,]*/g,
  // 1250 ₪ / 49.99 USD / 150 שקלים / 99 ש"ח
  /\d[\d.,]*\s?(?:[₪$€£]|ILS|USD|EUR|GBP|ש"ח|שקל(?:ים|ות)?|אגורות)/g,
];

// --- implementation ----------------------------------------------------------

/// Replaces every DIGIT inside each match of [pattern] with [MASK_CHAR],
/// leaving separators so a masked phone still reads as a phone.
function maskDigitsInMatches(input: string, pattern: RegExp): string {
  return input.replace(
    new RegExp(pattern.source, pattern.flags),
    (match) => match.replace(/\d/g, MASK_CHAR),
  );
}

/// Masks the tail of each email local part, keeping its first character and
/// the whole domain.
function maskEmailLocalParts(input: string): string {
  return input.replace(
    new RegExp(EMAIL_RE.source, EMAIL_RE.flags),
    (_match, first: string, rest: string, domain: string) =>
      `${first}${MASK_CHAR.repeat(rest.length)}${domain}`,
  );
}

/// Indices covered by a protected span.
function protectedIndices(input: string): Set<number> {
  const covered = new Set<number>();
  for (const pattern of PROTECTED_RES) {
    const re = new RegExp(pattern.source, pattern.flags);
    let match: RegExpExecArray | null = re.exec(input);
    while (match !== null) {
      for (let i = match.index; i < match.index + match[0].length; i += 1) {
        covered.add(i);
      }
      match = re.exec(input);
    }
  }
  return covered;
}

/// Masks runs of >= [MIN_CODE_DIGITS] digits that no protected span covers.
function maskUnprotectedRuns(input: string, covered: Set<number>): string {
  const out = input.split('');
  const re = /\d+/g;
  let match: RegExpExecArray | null = re.exec(input);
  while (match !== null) {
    const run = match[0];
    const start = match.index;
    if (run.length >= MIN_CODE_DIGITS) {
      let isProtected = false;
      for (let i = start; i < start + run.length; i += 1) {
        if (covered.has(i)) {
          isProtected = true;
          break;
        }
      }
      if (!isProtected) {
        for (let i = start; i < start + run.length; i += 1) {
          out[i] = MASK_CHAR;
        }
      }
    }
    match = re.exec(input);
  }
  return out.join('');
}

/// Applies the full policy to one human-readable string.
///
/// Length-preserving: the result always has the same length as [text], so
/// schema bounds (`min(1)`, `max(120)`, `max(240)`) hold unchanged.
export function maskSensitiveValues(text: string): string {
  let working = text;
  working = maskDigitsInMatches(working, CARD_RE);
  for (const phone of PHONE_RES) {
    working = maskDigitsInMatches(working, phone);
  }
  working = maskEmailLocalParts(working);
  return maskUnprotectedRuns(working, protectedIndices(working));
}
