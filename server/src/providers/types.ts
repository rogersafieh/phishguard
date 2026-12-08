// AI provider abstraction. The route (T043) depends only on this interface, so
// the real Anthropic provider and the test mock are interchangeable and local
// tests never touch the network or need an API key.

import type { ResponseLanguage } from '../content/response_language.ts';

/// Per-model token usage, reported to the cost-reconciliation path.
export interface UsageRecord {
  model: string;
  inputTokens: number;
  outputTokens: number;
}

/// Collects usage from each upstream attempt (primary + any retry) so the
/// caller can reconcile the cost reservation (research §11.2).
export type UsageSink = (usage: UsageRecord) => void;

export interface AnalyzeInput {
  requestId: string;
  text: string;
  /// The language the answer is written in: the user's app language, never
  /// the message's (Feature 010).
  language: ResponseLanguage;
  /// Combined with a per-attempt timeout inside the provider; firing it aborts
  /// the upstream call (research §12 — connection-close cancellation).
  signal: AbortSignal;
  usageSink: UsageSink;
}

export interface AnalyzeOutput {
  /// Raw structured tool output; validated against ModelAssessmentSchema (T036)
  /// by the caller — never trusted as a report until it passes (NFR-12).
  report: unknown;
  /// True when every attempt was refused by the safety classifier. The caller
  /// then synthesises an `unknown` RiskReport rather than an error (research §10).
  refused: boolean;
  /// Opaque id of the model that actually served the result, for the report's
  /// server-stamped `modelVersion`.
  modelVersion: string;
}

/// A text-analysis provider. Implementations MUST NOT log request/response
/// bodies and MUST honour `signal`.
export interface AnalyzeProvider {
  analyzeText(input: AnalyzeInput): Promise<AnalyzeOutput>;
}
