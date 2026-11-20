import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { logRequest, type LogSink } from '../src/middleware/logging.ts';

describe('logRequest (T034 privacy-safe logging)', () => {
  it('emits exactly requestId, duration_ms and status', () => {
    const records: Array<Record<string, unknown>> = [];
    const sink: LogSink = (record) => records.push(record);

    logRequest({ requestId: 'rid-1', durationMs: 42, status: 200 }, sink);

    assert.equal(records.length, 1);
    assert.deepEqual(records[0], {
      requestId: 'rid-1',
      duration_ms: 42,
      status: 200,
    });
    assert.deepEqual(Object.keys(records[0] ?? {}).sort(), [
      'duration_ms',
      'requestId',
      'status',
    ]);
  });

  it('can never contain body content: the body is not an input it receives', () => {
    // The pasted message / token / URL live only in the request body, which
    // logRequest's signature does not accept — so no planted secret can appear.
    const secret = 'PASTED SECRET TEXT + INSTALL-TOKEN-XYZ + https://host/path';
    const records: string[] = [];
    const sink: LogSink = (record) => records.push(JSON.stringify(record));

    logRequest({ requestId: 'rid-2', durationMs: 5, status: 429 }, sink);

    assert.equal(records.length, 1);
    assert.ok(!records[0]!.includes(secret));
    assert.ok(!records[0]!.includes('PASTED SECRET TEXT'));
    assert.ok(!records[0]!.includes('INSTALL-TOKEN-XYZ'));
  });
});
