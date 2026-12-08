// Feature 010: the report tool tells the model the exact shape the route
// accepts. Its schema was an empty object, so a real model had to guess the
// field names and the reason categories, and the strict validation would have
// refused most real answers. Captured through the `send` seam: no network.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import type Anthropic from '@anthropic-ai/sdk';
import { z } from 'zod';
import {
  MAX_COST_CENTS,
  MAX_REQUEST_INPUT_TOKENS,
  PROMPT_OVERHEAD_TOKEN_BOUND,
  TOOL_USE_SYSTEM_ALLOWANCE,
} from '../src/providers/budget.ts';
import {
  createClaudeProvider,
  PROMPT_SCAFFOLD_BYTES,
  reportInputSchema,
  type SendMessage,
} from '../src/providers/claude.ts';
import { defaultAssessment } from '../src/providers/mock.ts';
import { ModelAssessmentSchema } from '../src/schemas/risk_report.ts';

type Params = Anthropic.MessageCreateParamsNonStreaming;

/// Runs one analysis whose first attempt refuses, so both attempts' requests
/// are captured.
async function sentRequests(): Promise<Params[]> {
  const sent: Params[] = [];
  const send: SendMessage = async (params) => {
    sent.push(params);
    const refused = sent.length === 1;
    return {
      id: `msg_${sent.length}`,
      type: 'message',
      role: 'assistant',
      model: params.model,
      stop_reason: refused ? 'refusal' : 'tool_use',
      stop_sequence: null,
      usage: { input_tokens: 10, output_tokens: 10 },
      content: refused
        ? []
        : [{ type: 'tool_use', id: 't', name: 'emit_risk_report', input: defaultAssessment() }],
    } as unknown as Anthropic.Message;
  };
  await createClaudeProvider('unused', send).analyzeText({
    requestId: 'r',
    text: 'URGENT: pay now',
    language: 'en',
    signal: new AbortController().signal,
    usageSink: () => {},
  });
  return sent;
}

describe('the report tool schema', () => {
  it('is the JSON Schema of what the route accepts, on both attempts', async () => {
    const expected = z.toJSONSchema(ModelAssessmentSchema) as Record<string, unknown>;
    delete expected['$schema'];
    const sent = await sentRequests();
    assert.equal(sent.length, 2);
    for (const params of sent) {
      const tool = params.tools?.[0] as Anthropic.Tool;
      assert.equal(tool.name, 'emit_risk_report');
      assert.deepEqual(tool.input_schema, expected);
      assert.equal('strict' in tool, false, 'strict mode waits for a real request');
    }
  });

  it('names every required field, the categories and no extra keys', () => {
    const schema = reportInputSchema() as {
      type: string;
      required: string[];
      additionalProperties: boolean;
      properties: Record<string, { items?: { properties?: Record<string, { enum?: string[] }> } }>;
    };
    assert.equal(schema.type, 'object');
    assert.deepEqual([...schema.required].sort(), ['reasons', 'recommendedActions', 'riskLevel']);
    assert.equal(schema.additionalProperties, false);
    assert.deepEqual(
      schema.properties.reasons?.items?.properties?.category?.enum,
      ['urgency', 'credential_request', 'impersonation', 'url_structure', 'payment_request', 'other'],
    );
    assert.equal('$schema' in schema, false);
  });

  it('accepts what the route accepts', () => {
    assert.equal(ModelAssessmentSchema.safeParse(defaultAssessment()).success, true);
  });
});

describe('the cost bound covers the larger tool', () => {
  it('leaves room for the API’s own tool-use instructions', () => {
    assert.ok(PROMPT_SCAFFOLD_BYTES > 2000, 'the schema is really sent');
    assert.ok(PROMPT_SCAFFOLD_BYTES + TOOL_USE_SYSTEM_ALLOWANCE <= PROMPT_OVERHEAD_TOKEN_BOUND);
  });

  it('keeps the reservation at 6 cents', () => {
    assert.equal(MAX_REQUEST_INPUT_TOKENS, 5000 * 3 + PROMPT_OVERHEAD_TOKEN_BOUND);
    assert.equal(MAX_COST_CENTS, 6);
  });
});
