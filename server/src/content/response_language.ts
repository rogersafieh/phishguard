// Feature 010 (T1041): the language of the AI's answer.
//
// The answer follows the language the user chose for the app (FR-29), sent
// as the request's `localeHint`, and never the language the suspicious
// message is written in: a Hebrew speaker checking an English scam reads the
// result in Hebrew, and an English-interface user checking a Hebrew scam
// reads it in English.
//
// Only Hebrew and English are offered. Anything else, including a missing
// hint, answers in Hebrew, the app's default.

/// The languages an answer can be written in.
export type ResponseLanguage = 'he' | 'en';

/// The answer language for a request's `localeHint` (`he`, `en`, `en-US`, ...).
export function responseLanguageFor(localeHint: string | undefined): ResponseLanguage {
  const primary = (localeHint ?? '').split('-')[0]?.toLowerCase();
  return primary === 'en' ? 'en' : 'he';
}

/// The language's name as the system prompt states it.
export const LANGUAGE_NAMES: Readonly<Record<ResponseLanguage, string>> = {
  he: 'Hebrew',
  en: 'English',
};
