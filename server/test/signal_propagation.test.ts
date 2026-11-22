// T075: propagating the client's abort signal into the Anthropic SDK call is
// MANDATORY (research.md §12). Without it, a client disconnect leaves the
// upstream call running and we keep paying for an answer nobody will see.
//
// These are DEFENSIVE by design: each one fails if `{ signal: combined }` is
// dropped from the SDK call, or if the combination stops honouring the
// incoming signal. They do not merely check that *some* signal was passed —
// they check that aborting the caller's signal actually aborts what the SDK
// received, which a hard-coded `AbortSignal.timeout(...)` alone would not do.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  createClaudeProvider,
  type SendMessage,
} from '../src/providers/claude.ts';

const ASSESSMENT = {
  riskLevel: 'high',
  reasons: [{ category: 'urgency', text: 'דחוף' }],
  recommendedActions: ['אל תלחצו'],
};

/// Captures what the SDK was handed, and lets the test park the call so the
/// signal can be inspected and aborted while it is "in flight".
function captureSend(options: { park?: boolean } = {}): {
  send: SendMessage;
  received: AbortSignal[];
  release: () => void;
} {
  const received: AbortSignal[] = [];
  let release = (): void => {};
  const parked = new Promise<void>((resolve) => {
    release = resolve;
  });

  const send: SendMessage = async (params, requestOptions) => {
    received.push(requestOptions.signal);
    if (options.park === true) {
      await parked;
    }
    return {
      id: 'msg_1',
      type: 'message',
      role: 'assistant',
      model: params.model,
      stop_reason: 'end_turn',
      stop_sequence: null,
      usage: { input_tokens: 100, output_tokens: 50 },
      content: [
        {
          type: 'tool_use',
          id: 'tool_1',
          name: 'emit_risk_report',
          input: ASSESSMENT,
        },
      ],
    } as unknown as Awaited<ReturnType<SendMessage>>;
  };

  return { send, received, release: () => release() };
}

describe('abort signal reaches the SDK (T075)', () => {
  it('passes an AbortSignal on every attempt', async () => {
    const stub = captureSend();
    const provider = createClaudeProvider('unused-key', stub.send);

    await provider.analyzeText({
      requestId: 'rid-1',
      text: 'דחוף! אמת את פרטי התשלום.',
      signal: new AbortController().signal,
      usageSink: () => {},
    });

    assert.equal(stub.received.length, 1);
    assert.ok(stub.received[0] instanceof AbortSignal);
  });

  it('the signal the SDK gets aborts when the CLIENT aborts', async () => {
    // The assertion that matters. A provider that passed only its own
    // `AbortSignal.timeout(...)` would satisfy "an AbortSignal was passed"
    // while silently ignoring the client disconnect; this fails for it.
    const stub = captureSend({ park: true });
    const provider = createClaudeProvider('unused-key', stub.send);
    const controller = new AbortController();

    const pending = provider.analyzeText({
      requestId: 'rid-1',
      text: 'דחוף! אמת את פרטי התשלום.',
      signal: controller.signal,
      usageSink: () => {},
    });

    // Let the provider reach the SDK call.
    await Promise.resolve();
    assert.equal(stub.received.length, 1);
    const seen = stub.received[0]!;
    assert.equal(seen.aborted, false);

    controller.abort();
    assert.equal(
      seen.aborted,
      true,
      'aborting the client signal must abort the signal handed to the SDK',
    );

    stub.release();
    await pending.catch(() => undefined);
  });

  it('an already-aborted client signal is visible to the SDK call', async () => {
    const stub = captureSend();
    const provider = createClaudeProvider('unused-key', stub.send);

    await provider
      .analyzeText({
        requestId: 'rid-1',
        text: 'דחוף! אמת את פרטי התשלום.',
        signal: AbortSignal.abort(),
        usageSink: () => {},
      })
      .catch(() => undefined);

    // Whether the SDK rejects immediately or the provider short-circuits, the
    // signal must never arrive un-aborted.
    for (const signal of stub.received) {
      assert.equal(signal.aborted, true);
    }
  });

  it('each attempt gets its own live signal, not a reused stale one', async () => {
    // Two sequential analyses: the second must not inherit the first's
    // already-aborted signal.
    const first = new AbortController();
    const stub = captureSend();
    const provider = createClaudeProvider('unused-key', stub.send);

    await provider.analyzeText({
      requestId: 'rid-1',
      text: 'הודעה ראשונה',
      signal: first.signal,
      usageSink: () => {},
    });
    first.abort();

    await provider.analyzeText({
      requestId: 'rid-2',
      text: 'הודעה שנייה',
      signal: new AbortController().signal,
      usageSink: () => {},
    });

    assert.equal(stub.received.length, 2);
    assert.equal(stub.received[0]!.aborted, true, 'first was aborted after use');
    assert.equal(
      stub.received[1]!.aborted,
      false,
      'the second attempt must carry a fresh signal',
    );
  });
});
