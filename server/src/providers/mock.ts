// Deterministic in-memory provider for local tests. No network, no API key.
// Lets tests exercise the success path, the usage-sink/reconcile path, the
// double-refusal path and upstream failures without the Anthropic SDK.

import type { AnalyzeInput, AnalyzeOutput, AnalyzeProvider } from './types.ts';

export interface MockProviderOptions {
  /// Model assessment returned on the success path (the model-authored fields
  /// only). A valid default is used if omitted.
  report?: unknown;
  /// When true, simulates every attempt being refused → `refused: true`.
  refuseAlways?: boolean;
  /// Usage emitted to the sink, one record per simulated attempt.
  usage?: { model: string; inputTokens: number; outputTokens: number }[];
  /// When set, `analyzeText` rejects with this error (upstream failure path).
  throws?: unknown;
  /// Model id reported as having served the result.
  modelVersion?: string;
}

/// A schema-valid default assessment (model-authored fields only).
export function defaultAssessment(): unknown {
  return {
    riskLevel: 'low',
    reasons: [{ category: 'other', text: 'לא נמצאו סימנים מובהקים.' }],
    recommendedActions: ['המשיכו בזהירות.'],
    limitations: [],
    urlFindings: [],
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
        { model: 'claude-haiku-5-5', inputTokens: 1000, outputTokens: 400 },
      ];
      for (const record of usage) {
        input.usageSink(record);
      }

      if (options.throws !== undefined) {
        throw options.throws;
      }

      const modelVersion = options.modelVersion ?? 'claude-haiku-5-5';
      if (options.refuseAlways === true) {
        return { report: undefined, refused: true, modelVersion };
      }
      return {
        report: options.report ?? defaultAssessment(),
        refused: false,
        modelVersion,
      };
    },
  };
}
