// Feature 010, T1010: the request each attempt sends must be one the model
// accepts. Claude Sonnet 5.5 (the refusal fallback) answers a forced
// `tool_choice` with HTTP 400, so it asks with `auto`; Claude Haiku 5.5 (the
// primary) accepts the forced call. On API version 2026-10-21 no sampling
// parameter and no thinking budget may be sent at all. Driven through the
// `send` seam: no network, no key.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import type Anthropic from '@anthropic-ai/sdk';
import {
  createClaudeProvider,
  FALLBACK_MODEL,
  PRIMARY_MODEL,
  requestSettingsFor,
  type SendMessage,
} from '../src/providers/claude.ts';

type Params = Anthropic.MessageCreateParamsNonStreaming;

function capture(stopReasons: Array<'end_turn' | 'refusal'>): {
  send: SendMessage;
  sent: Params[];
} {
  const sent: Params[] = [];
  const send: SendMessage = async (params) => {
    const index = sent.length;
    sent.push(params);
    const refused = (stopReasons[index] ?? 'end_turn') === 'refusal';
    return {
      id: `msg_${index}`,
      type: 'message',
      role: 'assistant',
      model: params.model,
      stop_reason: refused ? 'refusal' : 'tool_use',
      stop_sequence: null,
      usage: { input_tokens: 10, output_tokens: 10 },
      content: refused
        ? []
        : [
            {
              type: 'tool_use',
              id: 't',
              name: 'emit_risk_report',
              input: { riskLevel: 'low' },
            },
          ],
    } as unknown as Anthropic.Message;
  };
  return { send, sent };
}

async function analyse(send: SendMessage): Promise<void> {
  await createClaudeProvider('unused', send).analyzeText({
    requestId: 'rid',
    text: 'הודעה לבדיקה',
    signal: new AbortController().signal,
    usageSink: () => {},
  });
}

describe('per-model request settings', () => {
  it('the primary (Claude Haiku 5.5) forces the report tool', () => {
    assert.equal(PRIMARY_MODEL, 'claude-haiku-5-5');
    assert.deepEqual(requestSettingsFor(PRIMARY_MODEL), {
      tool_choice: { type: 'tool', name: 'emit_risk_report' },
    });
  });

  it('the fallback (Claude Sonnet 5.5) never sends a forced tool choice', () => {
    assert.equal(FALLBACK_MODEL, 'claude-sonnet-5-5');
    const settings = requestSettingsFor(FALLBACK_MODEL);
    assert.equal(settings.tool_choice?.type, 'auto');
    assert.deepEqual(settings.output_config, { effort: 'low' });
  });

  it('a refused primary retries once, with the fallback settings', async () => {
    const { send, sent } = capture(['refusal', 'end_turn']);
    await analyse(send);
    assert.deepEqual(
      sent.map((p) => [p.model, p.tool_choice?.type]),
      [
        [PRIMARY_MODEL, 'tool'],
        [FALLBACK_MODEL, 'auto'],
      ],
    );
  });

  it('no attempt sends sampling parameters, a thinking budget or a prefill', async () => {
    const { send, sent } = capture(['refusal', 'end_turn']);
    await analyse(send);
    for (const params of sent) {
      const body = params as unknown as Record<string, unknown>;
      for (const key of ['temperature', 'top_p', 'top_k', 'fallbacks']) {
        assert.equal(key in body, false, `${params.model} sends ${key}`);
      }
      assert.deepEqual(params.thinking, { type: 'adaptive' });
      assert.equal(params.messages.length, 1);
      assert.equal(params.messages[0]?.role, 'user');
    }
  });
});
