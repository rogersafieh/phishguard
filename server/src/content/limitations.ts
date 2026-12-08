// Canonical user-facing limitation strings.
//
// CONTRACT NOTE (T102 / T111): `RiskReport.limitations` is `string[]` in the
// committed OpenAPI contract and risk-report schema — a list of sentences, not
// keyed entries. The task text speaks of a `report.limitations.language_scope`
// key; that is a DOCUMENTATION handle for this sentence, not a wire field, and
// introducing a keyed shape would be a breaking schema change. The contract is
// therefore left exactly as committed and the sentence below is the single
// source of truth on both sides:
//
//   - the server appends LANGUAGE_SCOPE_LIMITATION_HE verbatim (routes/analyze);
//   - the client (T111) asserts against the same literal, mirrored once in the
//     Flutter l10n layer and tested by equality with this value.
//
// They live in their own module, free of route and SDK imports, so the client
// parity test and any future contract fixture can import them without pulling
// the request pipeline in.

/// Documentation handle for the language-scope limitation. Not a wire field.
export const LANGUAGE_SCOPE_LIMITATION_KEY = 'report.limitations.language_scope';

/// Names the scope constraint WITHOUT identifying the language (T102, FR-016).
/// Changing this string is a client-visible change: update T111's expectation
/// in the same commit.
export const LANGUAGE_SCOPE_LIMITATION_HE =
  'ההודעה כוללת טקסט שחורג מהשפות הנתמכות, ולכן לא ניתן לקבוע רמת סיכון.';

/// The same limitation for an English answer (Feature 010). Byte-identical to
/// `reportLanguageScopeLimitation` in lib/l10n/app_en.arb, as the Hebrew one is
/// to app_he.arb.
export const LANGUAGE_SCOPE_LIMITATION_EN =
  'The message contains text outside the supported languages, so a risk level cannot be determined.';

/// The limitation in the answer's language.
export const LANGUAGE_SCOPE_LIMITATION: Readonly<Record<'he' | 'en', string>> = {
  he: LANGUAGE_SCOPE_LIMITATION_HE,
  en: LANGUAGE_SCOPE_LIMITATION_EN,
};
