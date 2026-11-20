// T034: privacy-safe request logging. By construction this module can only ever
// see `{ requestId, duration_ms, status }` — it takes those three values and
// nothing else, so the request/response body is structurally unreachable from
// here (NFR-07, Constitution VI; research §13).

/// The only fields a log line may contain.
export interface LogFields {
  requestId: string;
  durationMs: number;
  status: number;
}

/// Receives one formatted log record. Injected so tests can capture output.
export type LogSink = (record: {
  requestId: string;
  duration_ms: number;
  status: number;
}) => void;

const defaultSink: LogSink = (record) => {
  // eslint-disable-next-line no-console -- structured operational log line.
  console.log(JSON.stringify(record));
};

/// Emits exactly one privacy-safe log record for a completed request.
export function logRequest(fields: LogFields, sink: LogSink = defaultSink): void {
  sink({
    requestId: fields.requestId,
    duration_ms: fields.durationMs,
    status: fields.status,
  });
}
