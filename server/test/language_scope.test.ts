// T112: table-driven unit tests for the T102 language-scope safety net.
// Pure-function tests; nothing here involves the Workers runtime.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { evaluateLanguageScope } from '../src/providers/language_scope.ts';

function triggers(text: string): boolean {
  return evaluateLanguageScope(text).shouldOverrideToUnknown;
}

describe('evaluateLanguageScope — positive cases (must trigger)', () => {
  const positives: Array<[string, string]> = [
    ['pure Arabic', 'مرحبا بك! يرجى تأكيد حسابك على الرابط.'],
    [
      'pure Russian / Cyrillic',
      'Ваш пакет задержан в таможне. Оплатите сбор по ссылке.',
    ],
    ['pure Chinese (Han)', '您的包裹被海关扣留，请点击链接支付手续费。'],
    [
      'Japanese (Hiragana/Katakana/Han)',
      'お荷物が税関で止まっています。こちらから料金をお支払いください。',
    ],
    [
      'Arabic-dominant mixed with Hebrew',
      `${'مرحبا بك يرجى تأكيد حسابك على الرابط فورا قبل انتهاء المدة '.repeat(3)} שלום רב`,
    ],
    [
      'Russian with sprinkled English and a URL',
      'Срочно! Оплатите здесь: https://example.com now!',
    ],
  ];

  for (const [name, text] of positives) {
    it(name, () => {
      assert.equal(triggers(text), true);
    });
  }
});

describe('evaluateLanguageScope — negative cases (must NOT trigger)', () => {
  const negatives: Array<[string, string]> = [
    ['Hebrew-only short', 'חבילה דחופה, לחץ כאן.'],
    [
      'Hebrew-only long',
      'שלום רב, החבילה שלכם ממתינה במסוף המשלוחים ולא ניתן למסור אותה בשל חוב אגרה. '.repeat(
        4,
      ),
    ],
    [
      'English-only phishing',
      'URGENT: your parcel is held at customs. Pay the fee at https://example.com within 24 hours.',
    ],
    ['mixed Hebrew + English + URL', 'דחוף! Click https://example.com לאימות.'],
    [
      'Hebrew + English + emoji + numbers + punctuation',
      '⚠️ חבילה דחופה 🚚 — שלם 15 ₪ עכשיו!! See http://a.co',
    ],
    ['numbers and punctuation only', '1234567890 !@#$%^&*()_+-= .,/<>?[]{}'],
    ['emoji only', '👀😀🚀🎉🔥💯'],
    ['URL only', 'https://example.com/path?x=1&y=2#frag'],
    [
      'single decorative Greek glyph in a long English message',
      `The measured delta Δ between the two builds is negligible. ${'Technical notes follow in the appendix. '.repeat(3)}`,
    ],
    ['Hebrew with nikud + English in brackets', 'שָׁלוֹם (hello)'],
    [
      'heavy punctuation + bidi marks + ZWJ emoji',
      '‏!!! ??? --- ‎ 👨‍👩‍👧‍👦 👍🏽 ... ,,, ::: שלום hello',
    ],
  ];

  for (const [name, text] of negatives) {
    it(name, () => {
      assert.equal(triggers(text), false);
    });
  }
});

describe('evaluateLanguageScope — boundary / regression cases', () => {
  it('4 Cyrillic letters in an English message does NOT trigger (below floor)', () => {
    const text = 'Please verify your account роль now at the portal.';
    const result = evaluateLanguageScope(text);
    assert.equal(result.unsupportedCount, 4);
    assert.equal(result.shouldOverrideToUnknown, false);
  });

  it('5 Cyrillic letters out of 5 scriptable triggers (5/5 = 100%)', () => {
    const result = evaluateLanguageScope('привет 123 !!!');
    assert.equal(result.unsupportedCount, 6);
    assert.equal(result.scriptableCount, 6);
    assert.equal(result.shouldOverrideToUnknown, true);

    const exactlyFive = evaluateLanguageScope('приве');
    assert.equal(exactlyFive.unsupportedCount, 5);
    assert.equal(exactlyFive.scriptableCount, 5);
    assert.equal(exactlyFive.shouldOverrideToUnknown, true);
  });

  it('5 Cyrillic in a 40-letter message does NOT trigger (~11% < 15%)', () => {
    // 40 Latin letters + 5 Cyrillic => 5/45 ≈ 11.1 %.
    const text = `${'a'.repeat(40)}приве`;
    const result = evaluateLanguageScope(text);
    assert.equal(result.unsupportedCount, 5);
    assert.equal(result.scriptableCount, 45);
    assert.equal(result.shouldOverrideToUnknown, false);
  });

  it('10 Cyrillic in a 50-letter message triggers (~17% >= 15%)', () => {
    // 50 Latin letters + 10 Cyrillic => 10/60 ≈ 16.7 %.
    const text = `${'a'.repeat(50)}приветпри`.concat('в');
    const result = evaluateLanguageScope(text);
    assert.equal(result.unsupportedCount, 10);
    assert.equal(result.scriptableCount, 60);
    assert.equal(result.shouldOverrideToUnknown, true);
  });

  it('0 scriptable code points never triggers (division-by-zero guard)', () => {
    const result = evaluateLanguageScope('$$$ 1234 !!! 👀');
    assert.equal(result.scriptableCount, 0);
    assert.equal(result.unsupportedCount, 0);
    assert.equal(result.shouldOverrideToUnknown, false);
  });
});
