// Feature 010, T1041: the local stand-in answers in the language the Worker's
// real system prompt asks for, as a model would, so the device tests can
// check the answer language end to end. Starts the stand-in on a free
// loopback port; nothing leaves this computer.

import { after, before, describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { type ChildProcess, spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { systemPromptFor } from '../src/providers/claude.ts';

const STUB = fileURLToPath(new URL('../staging/ai-stub/anthropic_stub.mjs', import.meta.url));
const HEBREW_LETTER = /[֐-׿]/;

let child: ChildProcess;
let base = '';

before(async () => {
  child = spawn(process.execPath, [STUB, '0'], { stdio: ['ignore', 'pipe', 'inherit'] });
  base = await new Promise<string>((resolve, reject) => {
    child.once('error', reject);
    child.stdout?.on('data', (chunk: Buffer) => {
      const match = /listening on (http:\/\/127\.0\.0\.1:\d+)/.exec(chunk.toString('utf8'));
      if (match?.[1]) resolve(match[1]);
    });
  });
});

after(() => {
  child.kill();
});

async function reasons(system: string, text: string): Promise<string[]> {
  const response = await fetch(`${base}/v1/messages`, {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      'x-api-key': 'local-stub-placeholder-not-a-key',
      'anthropic-version': '2026-10-21',
    },
    body: JSON.stringify({
      model: 'claude-haiku-5-5',
      max_tokens: 2048,
      system,
      tool_choice: { type: 'tool', name: 'emit_risk_report' },
      tools: [{ name: 'emit_risk_report', input_schema: { type: 'object' } }],
      messages: [{ role: 'user', content: text }],
    }),
  });
  assert.equal(response.status, 200);
  const body = (await response.json()) as {
    content: Array<{ input: { reasons: Array<{ text: string }>; limitations: string[] } }>;
  };
  const input = body.content[0]?.input;
  assert.ok(input);
  return [...input.reasons.map((r) => r.text), ...input.limitations];
}

describe('the stand-in follows the requested answer language', () => {
  it("answers in English to the Worker's English prompt, for a Hebrew message", async () => {
    const texts = await reasons(systemPromptFor('en'), 'דחוף! שלמו היום בכרטיס אשראי');
    for (const text of texts) assert.doesNotMatch(text, HEBREW_LETTER, text);
    assert.ok(texts.some((t) => t.startsWith('Local stand-in answer: ')));
  });

  it("answers in Hebrew to the Worker's Hebrew prompt, for an English message", async () => {
    const texts = await reasons(systemPromptFor('he'), 'URGENT: pay with your card today');
    for (const text of texts) assert.match(text, HEBREW_LETTER, text);
    assert.ok(texts.some((t) => t.startsWith('תשובת דמה מקומית: ')));
  });
});
