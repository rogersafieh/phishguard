// T093 (US3) — the server half of the redacted-OTP flow.
//
// The client lets the user delete an OTP at the consent step before anything
// is sent (FR-004). This file is the server-side fixture that backs the US3
// Independent Test: "only the redacted version appears in anything the
// analysis sees or logs".
//
// The server cannot see what the user removed — it only ever receives the
// edited body — so these tests assert the three things that are actually the
// server's responsibility:
//
//  1. what it RECEIVES is exactly the redacted text, and the OTP reaches no
//     part of the request pipeline;
//  2. what it LOGS carries no message content at all, redacted or otherwise;
//  3. what it RETURNS cannot reintroduce digits the user removed — including
//     the case where the MODEL quotes or invents an OTP in an evidence
//     snippet, which `redactSnippet` masks before it can be rendered.
//
// (3) matters because the user's redaction would otherwise be undone by the
// model: deleting an OTP from the input is worthless if the report can print
// one back.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { createWorker } from '../src/router.ts';
import { createMockProvider } from '../src/providers/mock.ts';
import { redactSnippet } from '../src/routes/sanitize.ts';
import {
  drainWaitUntil,
  fakeEnv,
  fakeExecutionContext,
  type FakeEnvHandle,
} from './support/fake_env.ts';

const TOKEN = 'a'.repeat(40);
const REQUEST_ID = '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f';

// --- the shared fixture ------------------------------------------------------

/// The message as the user pasted it: a six-digit OTP plus a phone number.
const ORIGINAL =
  'דחוף! קוד האימות שלך הוא 998877. התקשרו 050-123-4567 לאישור מיד.';

/// The same message after the user deleted the OTP at the consent step. This
/// is the ONLY version the server is ever given.
const REDACTED = 'דחוף! קוד האימות שלך הוא . התקשרו 050-123-4567 לאישור מיד.';

/// The six-digit code the user removed.
const OTP = '998877';

interface Outcome {
  response: Response;
  body: string;
  logs: Array<Record<string, unknown>>;
  handle: FakeEnvHandle;
}

/// Posts [text] through the real router with a mock provider.
async function analyse(options: {
  text?: string;
  report?: unknown;
}): Promise<Outcome> {
  const logs: Array<Record<string, unknown>> = [];
  const handle = fakeEnv();
  const exec = fakeExecutionContext();

  const worker = createWorker({
    createProvider: () =>
      createMockProvider(
        options.report === undefined ? {} : { report: options.report },
      ),
    logSink: (record) => logs.push(record),
  });

  const response = await worker.fetch(
    new Request('https://proxy.example/v1/analyze', {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'X-Install-Token': TOKEN,
        'X-Client-Version': '1.0.0+1',
      },
      body: JSON.stringify({
        requestId: REQUEST_ID,
        text: options.text ?? REDACTED,
        localeHint: 'he',
        clientVersion: '1.0.0+1',
      }),
    }),
    handle.env,
    exec,
  );
  await drainWaitUntil(exec);

  return { response, body: await response.text(), logs, handle };
}

/// A model assessment quoting [snippet] as its evidence.
function reportQuoting(snippet: string): unknown {
  return {
    riskLevel: 'high',
    reasons: [
      {
        category: 'payment_request',
        text: 'ההודעה מבקשת אימות בדחיפות',
        evidenceSnippet: snippet,
      },
    ],
    recommendedActions: ['אל תמסרו קודי אימות'],
  };
}

// --- 1. what the server receives --------------------------------------------

describe('T093: the server only ever receives the redacted text', () => {
  it('accepts the redacted body and returns a report', async () => {
    const { response } = await analyse({});
    assert.equal(response.status, 200);
  });

  it('the OTP appears nowhere in the successful response', async () => {
    const { body } = await analyse({});
    assert.ok(!body.includes(OTP), `response leaked the OTP: ${body}`);
  });

  it('the fixture really is a redaction of the original', async () => {
    // Guards the fixture itself: if these drift, the tests below prove nothing.
    assert.ok(ORIGINAL.includes(OTP), 'the original must contain the OTP');
    assert.ok(!REDACTED.includes(OTP), 'the redacted text must not');
    assert.ok(
      REDACTED.includes('050-123-4567'),
      'the phone number the user chose to KEEP must still be present',
    );
  });
});

// --- 2. what the server logs ------------------------------------------------

describe('T093: nothing of the message reaches the log', () => {
  it('logs only requestId, duration and status', async () => {
    const { logs } = await analyse({});

    assert.equal(logs.length, 1);
    assert.deepEqual(Object.keys(logs[0] ?? {}).sort(), [
      'duration_ms',
      'requestId',
      'status',
    ]);
  });

  it('the log line carries neither the OTP nor the surviving text', async () => {
    const { logs } = await analyse({});
    const line = JSON.stringify(logs[0]);

    assert.ok(!line.includes(OTP));
    assert.ok(!line.includes('050-123-4567'));
    assert.ok(!line.includes('קוד האימות'));
  });

  it('a rejected request logs no message content either', async () => {
    // Even the un-redacted original, if it somehow arrived and was rejected,
    // must not be logged.
    const { logs, response } = await analyse({
      text: `${ORIGINAL}${'א'.repeat(5000)}`,
    });

    assert.equal(response.status, 400);
    const line = JSON.stringify(logs[0]);
    assert.ok(!line.includes(OTP));
    assert.ok(!line.includes('קוד האימות'));
  });

  it('a rejected request does not echo the text in its error body', async () => {
    const { body, response } = await analyse({
      text: `${ORIGINAL}${'א'.repeat(5000)}`,
    });

    assert.equal(response.status, 400);
    assert.ok(!body.includes(OTP));
    assert.ok(!body.includes('קוד האימות'));
  });
});

// --- 3. what the server returns ---------------------------------------------

describe('T093: the report cannot reintroduce removed digits', () => {
  it('masks an OTP the model quotes back in an evidence snippet', async () => {
    // The user deleted this code. If the model emits it anyway — quoting a
    // cached copy, or inventing one — the server must mask it before the
    // client can render it, or the redaction was pointless.
    const { body, response } = await analyse({
      report: reportQuoting(`קוד האימות הוא ${OTP}`),
    });

    assert.equal(response.status, 200);
    assert.ok(!body.includes(OTP), `report leaked the OTP: ${body}`);
    assert.ok(body.includes('•'), 'the digits should be masked, not dropped');
  });

  it('masks the phone number the user chose to keep', async () => {
    // Keeping it in the INPUT is the user's call; printing it back in a
    // quotable evidence snippet is not something we need to do.
    const { body } = await analyse({
      report: reportQuoting('התקשרו 0501234567 לאישור'),
    });

    assert.ok(!body.includes('0501234567'));
  });

  it('leaves non-sensitive evidence readable', async () => {
    // Masking must not be so broad that the evidence becomes useless.
    const quote = 'ההודעה דורשת פעולה מיידית';
    const { body } = await analyse({ report: reportQuoting(quote) });

    assert.ok(body.includes(quote));
  });

  it('preserves snippet length when masking', async () => {
    // `redactSnippet` is length-preserving, so the 120-char contract bound
    // still holds after masking.
    const quote = `קוד ${OTP} בתוקף`;
    assert.equal(redactSnippet(quote).length, quote.length);
  });

  it('masks every digit run in a snippet, not just the first', async () => {
    const { body } = await analyse({
      report: reportQuoting(`קוד ${OTP} וגם 4580123412341234`),
    });

    assert.ok(!body.includes(OTP));
    assert.ok(!body.includes('4580123412341234'));
  });

  it('masks an OTP the model puts in a REASON SENTENCE (T117)', async () => {
    // This was the gap T093 surfaced: only evidence snippets were masked, so
    // a model writing the code into its own prose leaked it. The T117 policy
    // now covers every model-authored human-readable field.
    const { response, body } = await analyse({
      report: {
        riskLevel: 'high',
        reasons: [{ category: 'payment_request', text: `הקוד ${OTP} נדרש` }],
        recommendedActions: ['אל תמסרו קודים'],
      },
    });

    assert.equal(response.status, 200);
    assert.ok(!body.includes(OTP), `reason prose leaked the OTP: ${body}`);
  });

  it('masks an OTP in a RECOMMENDED ACTION', async () => {
    const { body } = await analyse({
      report: {
        riskLevel: 'high',
        reasons: [{ category: 'urgency', text: 'דחיפות חריגה' }],
        recommendedActions: [`אל תמסרו את הקוד ${OTP} לאף אחד`],
      },
    });

    assert.ok(!body.includes(OTP), `recommendedActions leaked: ${body}`);
  });

  it('masks an OTP in a LIMITATION', async () => {
    const { body } = await analyse({
      report: {
        riskLevel: 'unknown',
        reasons: [{ category: 'other', text: 'לא ניתן להעריך' }],
        recommendedActions: ['אמתו בערוץ רשמי'],
        limitations: [`לא נבדק הקוד ${OTP}`],
      },
    });

    assert.ok(!body.includes(OTP), `limitations leaked: ${body}`);
  });

  it('masks a phone number in a URL finding limit', async () => {
    const { body } = await analyse({
      report: {
        riskLevel: 'high',
        reasons: [{ category: 'url_structure', text: 'דומיין חשוד' }],
        recommendedActions: ['אל תלחצו'],
        urlFindings: [
          {
            host: 'isr-post-delivery.co',
            flags: ['look_alike_domain'],
            limits: ['מפנה למספר 050-123-4567'],
          },
        ],
      },
    });

    assert.ok(!body.includes('050-123-4567'), body);
    // The host itself stays readable — it is the look-alike evidence.
    assert.ok(body.includes('isr-post-delivery.co'), body);
  });

  it('keeps a legitimate amount and date readable in reason prose', async () => {
    // The other half of the policy: masking must not destroy the evidence.
    const { body } = await analyse({
      report: {
        riskLevel: 'high',
        reasons: [
          {
            category: 'payment_request',
            text: 'ההודעה דורשת 150 ₪ עד 15/03/2026',
          },
        ],
        recommendedActions: ['אמתו מול הגוף הרשמי'],
      },
    });

    assert.ok(body.includes('150'), body);
    assert.ok(body.includes('15/03/2026'), body);
  });

  it('leaves the canonical language-scope limitation byte-identical', async () => {
    // T111 matches this sentence exactly on the client. It carries no digits,
    // so masking must be a no-op — asserted so a future policy change that
    // touched it would fail here rather than silently break the client.
    const canonical =
      'ההודעה כוללת טקסט שחורג מהשפות הנתמכות, ולכן לא ניתן לקבוע רמת סיכון.';
    const { body } = await analyse({
      report: {
        riskLevel: 'unknown',
        reasons: [{ category: 'other', text: 'לא ניתן להעריך' }],
        recommendedActions: ['אמתו בערוץ רשמי'],
        limitations: [canonical],
      },
    });

    assert.ok(body.includes(canonical), 'the canonical sentence changed');
  });
});
