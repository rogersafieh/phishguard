/// Pure redaction helpers for masking identifying details.
///
/// No Flutter imports. Used by log interceptors (so request/response bodies
/// are never logged in the clear) and by the client-side re-check of
/// server-provided `evidenceSnippet`s (`data-model.md` §1.5 — max 120 chars,
/// already masked by the server; re-truncated here defensively).
library;

/// Replaces every run of two or more digits with asterisks of the same
/// length, preserving non-digit characters. Short 1-digit runs (e.g. a lone
/// price digit) are left intact.
String maskDigits(String input) =>
    input.replaceAllMapped(RegExp(r'\d{2,}'), (m) => '*' * m.group(0)!.length);

/// Masks the local part of any email address, keeping the first character and
/// the domain for context: `jane.doe@example.com` → `j***@example.com`.
String maskEmail(String input) => input.replaceAllMapped(
      RegExp(r'([A-Za-z0-9._%+-])[A-Za-z0-9._%+-]*(@[A-Za-z0-9.-]+\.[A-Za-z]+)'),
      (m) => '${m.group(1)}***${m.group(2)}',
    );

/// Masks phone-number-like sequences (7+ digits, optionally with spaces,
/// dashes, parentheses, or a leading `+`), keeping only the last two digits.
String maskPhone(String input) => input.replaceAllMapped(
      RegExp(r'\+?[\d()\s-]{7,}\d'),
      (m) {
        final raw = m.group(0)!;
        final digits = raw.replaceAll(RegExp(r'\D'), '');
        if (digits.length < 7) {
          return raw;
        }
        final last2 = digits.substring(digits.length - 2);
        return '***$last2';
      },
    );

/// Contract bound on a reason's evidence quote
/// (`data-model.md: RiskReason.evidenceSnippet`).
const int kMaxEvidenceSnippetLength = 120;

/// Truncates [input] to at most [maxLen] characters, appending a single
/// ellipsis when truncation occurs. [maxLen] must be positive.
String truncateSnippet(String input, int maxLen) {
  assert(maxLen > 0, 'maxLen must be positive');
  if (input.length <= maxLen) {
    return input;
  }
  return '${input.substring(0, maxLen - 1)}…';
}
