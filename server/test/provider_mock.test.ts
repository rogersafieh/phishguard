import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { createMockProvider } from '../src/providers/mock.ts';
import type { UsageRecord } from '../src/providers/types.ts';
import { ModelAssessmentSchema } from '../src/schemas/risk_report.ts';

function freshSignal(): AbortSignal {
  return new AbortController().signal;
}

describe('createMockProvider', () => {
  it('returns a schema-valid report and records usage on the success path', async () => {
    const usage: UsageRecord[] = [];
    const provider = createMockProvider();

    const out = await provider.analyzeText({
      requestId: '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f',
      text: 'suspicious message',
      signal: freshSignal(),
      usageSink: (u) => usage.push(u),
    });

    assert.equal(out.refused, false);
    // The provider returns the MODEL-authored fields only; the route stamps
    // requestId / modelVersion / policyVersion / analyzedAt itself.
    assert.equal(ModelAssessmentSchema.safeParse(out.report).success, true);
    assert.equal(out.modelVersion, 'claude-haiku-5-5');
    assert.equal(usage.length, 1);
    assert.ok(usage[0]!.inputTokens > 0);
  });

  it('simulates a double refusal when configured', async () => {
    const provider = createMockProvider({ refuseAlways: true });
    const out = await provider.analyzeText({
      requestId: 'r',
      text: 't',
      signal: freshSignal(),
      usageSink: () => {},
    });
    assert.equal(out.refused, true);
    assert.equal(out.report, undefined);
  });

  it('honours an already-aborted signal', async () => {
    const provider = createMockProvider();
    await assert.rejects(
      provider.analyzeText({
        requestId: 'r',
        text: 't',
        signal: AbortSignal.abort(),
        usageSink: () => {},
      }),
    );
  });
});
