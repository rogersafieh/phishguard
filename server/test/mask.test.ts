// T117: the report-sanitisation policy.
//
// Two halves, and BOTH are load-bearing:
//   - sensitive identifiers must not survive any human-readable field;
//   - ordinary dates, times, prices and quantities must survive, or the
//     evidence stops explaining anything and users learn to ignore it.
//
// A policy that only did the first half would be easy and useless.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  MASK_CHAR,
  maskSensitiveValues,
  MIN_CODE_DIGITS,
} from '../src/routes/mask.ts';

/// Digits that must not appear in the output.
function assertMasked(input: string, secret: string): void {
  const out = maskSensitiveValues(input);
  assert.ok(
    !out.includes(secret),
    `"${secret}" survived masking of "${input}" → "${out}"`,
  );
}

/// Text that must come through untouched.
function assertUnchanged(input: string): void {
  assert.equal(
    maskSensitiveValues(input),
    input,
    `"${input}" should not have been masked`,
  );
}

describe('masks one-time codes', () => {
  const codes: Array<[string, string]> = [
    ['קוד האימות שלך הוא 998877', '998877'],
    ['your verification code is 1234', '1234'],
    ['OTP: 54321', '54321'],
    ['הזינו 12345678 באתר', '12345678'],
    ['code=870355 expires soon', '870355'],
  ];

  for (const [input, secret] of codes) {
    it(`masks "${secret}"`, () => assertMasked(input, secret));
  }

  it(`masks a run of exactly ${MIN_CODE_DIGITS} digits`, () => {
    assertMasked('קוד 4821', '4821');
  });

  it(`leaves a run of ${MIN_CODE_DIGITS - 1} digits alone`, () => {
    assertUnchanged('עד 321 ימים');
  });
});

describe('masks phone numbers', () => {
  const phones: Array<[string, string]> = [
    ['התקשרו 050-123-4567 מיד', '4567'],
    ['call 0501234567 now', '0501234567'],
    ['חייגו 03-1234567', '1234567'],
    ['ring +972-50-123-4567', '4567'],
    ['phone +972 50 1234567', '1234567'],
  ];

  for (const [input, secret] of phones) {
    it(`masks the digits of "${input}"`, () => assertMasked(input, secret));
  }

  it('keeps the separators so a masked phone still reads as a phone', () => {
    const out = maskSensitiveValues('התקשרו 050-123-4567 מיד');
    assert.ok(out.includes('-'), out);
    assert.ok(!/\d/.test(out), `no digit should remain: ${out}`);
  });
});

describe('masks card and account numbers', () => {
  it('masks an unseparated 16-digit card', () => {
    assertMasked('כרטיס 4580123412341234 בתוקף', '4580123412341234');
  });

  it('masks a space-grouped card', () => {
    assertMasked('card 4580 1234 1234 1234', '4580');
  });

  it('masks a hyphen-grouped card', () => {
    assertMasked('card 4580-1234-1234-1234', '1234');
  });

  it('masks a long account or reference number', () => {
    assertMasked('חשבון 123456789 יחויב', '123456789');
  });
});

describe('masks email local parts but keeps the domain', () => {
  it('keeps the first character and the whole domain', () => {
    assert.equal(
      maskSensitiveValues('פנו אל jane.doe@example.com'),
      `פנו אל j${MASK_CHAR.repeat(7)}@example.com`,
    );
  });

  it('keeps a look-alike domain readable — it IS the evidence', () => {
    const out = maskSensitiveValues('from support@paypa1-secure.com');
    assert.ok(out.includes('@paypa1-secure.com'), out);
    assert.ok(!out.includes('support@'), out);
  });
});

describe('does NOT mask legitimate dates', () => {
  const dates: string[] = [
    'התשלום עד 15/03/2026',
    'due 2026-03-15',
    'בתוקף עד 15.3.26',
    'expires 31-12-2026',
    'מועד 1/1/2027',
  ];

  for (const input of dates) {
    it(`keeps "${input}" readable`, () => assertUnchanged(input));
  }
});

describe('does NOT mask legitimate times', () => {
  for (const input of ['עד 14:30', 'at 09:05', 'by 23:59:59']) {
    it(`keeps "${input}" readable`, () => assertUnchanged(input));
  }
});

describe('does NOT mask prices and monetary amounts', () => {
  const amounts: string[] = [
    'לשלם 150 ₪ עד מחר',
    'שלם ₪1250 עכשיו',
    'pay $49.99 now',
    'charge €1,250.50 today',
    'סכום 1250 ש"ח',
    'amount 2500 ILS',
    'fee 1999 USD',
    'עלות 350 שקלים',
  ];

  for (const input of amounts) {
    it(`keeps "${input}" readable`, () => assertUnchanged(input));
  }

  it('keeps a grouped amount readable without needing a rule', () => {
    // Each run in 1,250.50 is at most 3 digits, so nothing applies.
    assertUnchanged('הועבר 1,250.50 לחשבון');
  });
});

describe('does NOT mask percentages or small quantities', () => {
  for (const input of [
    'הנחה 50%',
    'discount 12.5 %',
    'תוך 3 ימים',
    'within 24 hours',
    'ב-2 הודעות',
    'עד 999 פעמים',
  ]) {
    it(`keeps "${input}" readable`, () => assertUnchanged(input));
  }
});

describe('policy mechanics', () => {
  it('is length-preserving, so schema bounds still hold', () => {
    for (const input of [
      'קוד 998877 בתוקף',
      'card 4580 1234 1234 1234',
      'jane.doe@example.com',
      'התקשרו 050-123-4567',
    ]) {
      assert.equal(
        maskSensitiveValues(input).length,
        input.length,
        `length changed for "${input}"`,
      );
    }
  });

  it('never empties a non-empty string (schema min(1))', () => {
    for (const input of ['998877', '0501234567', '1']) {
      assert.ok(maskSensitiveValues(input).length > 0);
    }
  });

  it('is idempotent — masking a masked string changes nothing', () => {
    const once = maskSensitiveValues('קוד 998877 וטלפון 050-123-4567');
    assert.equal(maskSensitiveValues(once), once);
  });

  it('is a no-op on text with no digits', () => {
    assertUnchanged('ההודעה מבקשת פרטי תשלום בדחיפות');
  });

  it('handles an empty string', () => {
    assert.equal(maskSensitiveValues(''), '');
  });

  it('masks every occurrence, not only the first', () => {
    const out = maskSensitiveValues('קוד 998877 וגם קוד 112233');
    assert.ok(!out.includes('998877'), out);
    assert.ok(!out.includes('112233'), out);
  });

  it('masks a code while keeping an amount in the same sentence', () => {
    // The combination is the real test: a blanket digit mask would destroy
    // the amount, and a protection-only rule would leak the code.
    const out = maskSensitiveValues('הזינו קוד 998877 כדי לשלם 150 ₪');
    assert.ok(!out.includes('998877'), out);
    assert.ok(out.includes('150 ₪'), out);
  });

  it('masks a code while keeping a date in the same sentence', () => {
    const out = maskSensitiveValues('קוד 445566 בתוקף עד 15/03/2026');
    assert.ok(!out.includes('445566'), out);
    assert.ok(out.includes('15/03/2026'), out);
  });

  it('does not let a phone be mistaken for a date and protected', () => {
    // "050-123" matches a dd-mm date shape. Phones are masked BEFORE the
    // protection pass precisely so this cannot happen.
    const out = maskSensitiveValues('התקשרו 050-123-4567');
    assert.ok(!/\d/.test(out), `digits survived: ${out}`);
  });
});

describe('documented limitations', () => {
  it('masks a bare four-digit year (fails safe)', () => {
    // Ambiguous between a year and a code; masking is the safe reading.
    const out = maskSensitiveValues('בתוקף עד 2026');
    assert.ok(!out.includes('2026'), out);
  });

  it('but keeps that year when written as part of a date', () => {
    assertUnchanged('בתוקף עד 15/03/2026');
  });

  it('does not detect spelled-out digits', () => {
    // No semantic analysis is attempted; recorded so it is not a surprise.
    assertUnchanged('the code is nine nine eight eight seven seven');
  });
});
