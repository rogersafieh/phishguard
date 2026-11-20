// Deterministic in-memory provider for local tests. No network, no API key.
// Lets tests exercise the success path, the usage-sink/reconcile path, and the
// double-refusal path without the Anthropic SDK (requirement: mock providers
// for local tests).

import type {
  AnalyzeInput,
  AnalyzeOutput,
  AnalyzeProvider,
} from './types.ts';

export interface MockProviderOptions {
  /// Report returned on the success path. A valid default is used if omitted.
  report?: unknown;
  /// When true, simulates both models refusing → `refused: true`.
  refuseAlways?: boolean;
  /// Usage emitted to the sink per attempt (defaults to one small record).
  usage?: { model: string; inputTokens: number; outputTokens: number }[];
}

function defaultReport(requestId: string): unknown {
  return {
    requestId,
    riskLevel: 'low',
    reasons: [{ category: 'other', text: 'לא נמצאו סימנים מובהקים.' }],
    recommendedActions: ['המשיכו בזהירות.'],
    limitations: [],
    urlFindings: [],
    modelVersion: 'mock-1',
    policyVersion: '1.0.0',
    analyzedAt: '2026-01-01T00:00:00.000Z',
  };
}

/// Builds a mock [AnalyzeProvider].
export function createMockProvider(
  options: MockProviderOptions = {},
): AnalyzeProvider {
  return {
    async analyzeText(input: AnalyzeInput): Promise<AnalyzeOutput> {
      // Honour cancellation like the real provider would.
      input.signal.throwIfAborted();

      const usage = options.usage ?? [
        { model: 'mock-1', inputTokens: 100, outputTokens: 50 },
      ];
      for (const record of usage) {
        input.usageSink(record);
      }

      if (options.refuseAlways === true) {
        return { report: undefined, refused: true };
      }
      return {
        report: options.report ?? defaultReport(input.requestId),
        refused: false,
      };
    },
  };
}
