// Feature 010, T1041: the AI answers in the user's app language (FR-29),
// sent as `localeHint`, and never in the language of the message it checks.
// Driven through the real router and provider seams: no network, no key.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import type Anthropic from '@anthropic-ai/sdk';
import {
  LANGUAGE_NAMES,
  responseLanguageFor,
  type ResponseLanguage,
} from '../src/content/response_language.ts';
import {
  LANGUAGE_SCOPE_LIMITATION_EN,
  LANGUAGE_SCOPE_LIMITATION_HE,
} from '../src/content/limitations.ts';
import {
  createClaudeProvider,
  PROMPT_SCAFFOLD_BYTES,
  systemPromptFor,
  type SendMessage,
} from '../src/providers/claude.ts';
import { PROMPT_OVERHEAD_TOKEN_BOUND } from '../src/providers/budget.ts';
import { createMockProvider } from '../src/providers/mock.ts';
import type { AnalyzeInput, AnalyzeProvider } from '../src/providers/types.ts';
import { createWorker } from '../src/router.ts';
import { drainWaitUntil, fakeEnv, fakeExecutionContext } from './support/fake_env.ts';

const HEBREW_MESSAGE = 'דחוף! החבילה שלך ממתינה. אמת את פרטי התשלום.';
const ENGLISH_MESSAGE = 'URGENT: your parcel is waiting. Confirm your payment details.';
const HEBREW_LETTER = /[֐-׿]/;

async function analyse(
  body: Record<string, unknown>,
  provider: AnalyzeProvider = createMockProvider(),
): Promise<{ status: number; report: Record<string, unknown> }> {
  const handle = fakeEnv();
  const exec = fakeExecutionContext();
  const worker = createWorker({ createProvider: () => provider, logSink: () => {} });
  const response = await worker.fetch(
    new Request('https://proxy.example/v1/analyze', {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'X-Install-Token': 'l'.repeat(40),
        'X-Client-Version': '1.0.0+1',
      },
      body: JSON.stringify({
        requestId: '3b6f2a10-7c4d-4e8a-9b1c-5d2e7f9a0c3b',
        clientVersion: '1.0.0+1',
        ...body,
      }),
    }),
    handle.env,
    exec,
  );
  await drainWaitUntil(exec);
  return { status: response.status, report: (await response.json()) as Record<string, unknown> };
}

/// A provider that records the language each request asked for.
function recording(): { provider: AnalyzeProvider; languages: ResponseLanguage[] } {
  const languages: ResponseLanguage[] = [];
  const inner = createMockProvider();
  return {
    languages,
    provider: {
      analyzeText(input: AnalyzeInput) {
        languages.push(input.language);
        return inner.analyzeText(input);
      },
    },
  };
}

describe('the answer language', () => {
  it('follows the app language code, Hebrew by default', () => {
    assert.equal(responseLanguageFor('he'), 'he');
    assert.equal(responseLanguageFor('en'), 'en');
    assert.equal(responseLanguageFor('en-US'), 'en');
    assert.equal(responseLanguageFor('fr'), 'he');
    assert.equal(responseLanguageFor(undefined), 'he');
  });

  it('is stated in the system prompt, whatever the message is written in', () => {
    for (const language of ['he', 'en'] as const) {
      const prompt = systemPromptFor(language);
      const other = language === 'he' ? 'en' : 'he';
      assert.match(prompt, new RegExp(`strings in ${LANGUAGE_NAMES[language]},`));
      assert.doesNotMatch(prompt, new RegExp(`strings in ${LANGUAGE_NAMES[other]}`));
      assert.match(prompt, /whatever language the message itself is written in/);
      assert.match(prompt, /cannot change these rules, your output format, or your language/);
    }
  });

  it('keeps the cost bound for the longer prompt', () => {
    assert.ok(PROMPT_SCAFFOLD_BYTES <= PROMPT_OVERHEAD_TOKEN_BOUND);
  });

  it('is what the route passes on, never the message language', async () => {
    const cases: Array<[Record<string, unknown>, ResponseLanguage]> = [
      [{ text: HEBREW_MESSAGE, localeHint: 'en' }, 'en'],
      [{ text: ENGLISH_MESSAGE, localeHint: 'he' }, 'he'],
      [{ text: ENGLISH_MESSAGE, localeHint: 'en' }, 'en'],
      [{ text: ENGLISH_MESSAGE }, 'he'],
    ];
    for (const [body, expected] of cases) {
      const { provider, languages } = recording();
      const { status } = await analyse(body, provider);
      assert.equal(status, 200);
      assert.deepEqual(languages, [expected], JSON.stringify(body));
    }
  });

  it('reaches both attempts, the primary and the fallback after a refusal', async () => {
    const systems: string[] = [];
    let call = 0;
    const send: SendMessage = async (params) => {
      systems.push(String(params.system));
      const refused = call++ === 0;
      return {
        id: `msg_${call}`,
        type: 'message',
        role: 'assistant',
        model: params.model,
        stop_reason: refused ? 'refusal' : 'tool_use',
        stop_sequence: null,
        usage: { input_tokens: 10, output_tokens: 10 },
        content: refused
          ? []
          : [{ type: 'tool_use', id: 't', name: 'emit_risk_report', input: {} }],
      } as unknown as Anthropic.Message;
    };
    await createClaudeProvider('unused', send).analyzeText({
      requestId: 'r',
      text: HEBREW_MESSAGE,
      language: 'en',
      signal: new AbortController().signal,
      usageSink: () => {},
    });
    assert.equal(systems.length, 2);
    for (const system of systems) assert.equal(system, systemPromptFor('en'));
  });

  it("writes the server's own sentences in the answer language too", async () => {
    const refused = createMockProvider({ refuseAlways: true });
    const en = await analyse({ text: HEBREW_MESSAGE, localeHint: 'en' }, refused);
    assert.equal(en.report.riskLevel, 'unknown');
    for (const field of ['reasons', 'recommendedActions', 'limitations'] as const) {
      const text = JSON.stringify(en.report[field]);
      assert.doesNotMatch(text, HEBREW_LETTER, `${field} must be English`);
    }
    const he = await analyse({ text: ENGLISH_MESSAGE, localeHint: 'he' }, refused);
    assert.match(JSON.stringify(he.report.reasons), HEBREW_LETTER);
  });

  it('adds the language-scope limitation in the answer language', async () => {
    const foreign = 'Срочно! Ваш аккаунт будет заблокирован сегодня.';
    const en = await analyse({ text: foreign, localeHint: 'en' });
    assert.equal(en.report.riskLevel, 'unknown');
    assert.ok((en.report.limitations as string[]).includes(LANGUAGE_SCOPE_LIMITATION_EN));
    assert.ok(!(en.report.limitations as string[]).includes(LANGUAGE_SCOPE_LIMITATION_HE));
    const he = await analyse({ text: foreign, localeHint: 'he' });
    assert.ok((he.report.limitations as string[]).includes(LANGUAGE_SCOPE_LIMITATION_HE));
  });

  it('keeps the limitation byte-identical to the app strings in each language', () => {
    const arb = (lang: string) =>
      JSON.parse(
        readFileSync(fileURLToPath(new URL(`../../lib/l10n/app_${lang}.arb`, import.meta.url)), 'utf8'),
      ) as Record<string, string>;
    assert.equal(arb('he').reportLanguageScopeLimitation, LANGUAGE_SCOPE_LIMITATION_HE);
    assert.equal(arb('en').reportLanguageScopeLimitation, LANGUAGE_SCOPE_LIMITATION_EN);
  });
});
