import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { RiskReportSchema } from '../src/schemas/risk_report.ts';

function validReport(): Record<string, unknown> {
  return {
    requestId: '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f',
    riskLevel: 'high',
    reasons: [
      { category: 'urgency', text: 'ההודעה דורשת פעולה מיידית.' },
      {
        category: 'url_structure',
        text: 'הקישור מפנה לדומיין חשוד.',
        evidenceSnippet: 'example-isr-post.co',
      },
    ],
    recommendedActions: ['אל תלחצו על הקישור.'],
    limitations: [],
    urlFindings: [{ host: 'example-isr-post.co', flags: ['look_alike_domain'] }],
    modelVersion: 'claude-haiku-5-5',
    policyVersion: '1.0.0',
    analyzedAt: '2026-11-20T09:00:00.000Z',
  };
}

describe('RiskReportSchema (T036)', () => {
  it('accepts a valid report', () => {
    assert.equal(RiskReportSchema.safeParse(validReport()).success, true);
  });

  it('rejects an unknown extra field (strict / additionalProperties:false)', () => {
    const bad = { ...validReport(), probability: 0.9 };
    assert.equal(RiskReportSchema.safeParse(bad).success, false);
  });

  it('rejects a riskLevel outside the enum', () => {
    const bad = { ...validReport(), riskLevel: 'definitely_phishing' };
    assert.equal(RiskReportSchema.safeParse(bad).success, false);
  });

  it('rejects an empty reasons array (minItems: 1)', () => {
    const bad = { ...validReport(), reasons: [] };
    assert.equal(RiskReportSchema.safeParse(bad).success, false);
  });

  it('rejects an empty recommendedActions array (minItems: 1)', () => {
    const bad = { ...validReport(), recommendedActions: [] };
    assert.equal(RiskReportSchema.safeParse(bad).success, false);
  });

  it('rejects a non-uuid requestId', () => {
    const bad = { ...validReport(), requestId: 'not-a-uuid' };
    assert.equal(RiskReportSchema.safeParse(bad).success, false);
  });
});
