// Guards for the LOCAL D1 backend, from the ECONNABORTED investigation
// (2026-11-25; staging/eval/d1_diagnostic.ts).
//
// Evidence. One miniflare instance ran 30 consecutive 500-statement batches, idle
// gaps up to 6 s, and batches up to 2,000 statements with ZERO failures
// (a further 20 batches with every CPU core saturated also had none). Two
// instances running AT ONCE failed 4 of 40 batches with ECONNRESET. The saved
// crash (`write ECONNABORTED` while undici wrote a request body) also happened
// with a second miniflare instance running. The mechanism inside miniflare and
// workerd is NOT established; the trigger is.
//
// So: (1) only ONE local D1 instance may run on the machine at a time, enforced
// by a lock; (2) a transport failure is a typed error whose outcome is
// "unknown", never a bare TypeError, so a caller can recover instead of dying.
// A sync is crash-safe (a killed sync leaves the active generation untouched
// and the next one recovers), which is what makes "fail loudly and recover" safe.

import { mkdirSync, readFileSync, unlinkSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { randomBytes } from 'node:crypto';

export class LocalD1BusyError extends Error {
  readonly holderPid: number;
  constructor(holderPid: number, lockPath: string) {
    super(
      `another local D1 instance (pid ${holderPid}) holds ${lockPath}; run one at a time. ` +
        'Two simultaneous miniflare instances reproduced the ECONNRESET/ECONNABORTED failure.',
    );
    this.name = 'LocalD1BusyError';
    this.holderPid = holderPid;
  }
}

/// A request that may or may not have reached the database.
export class LocalD1TransportError extends Error {
  readonly code: string;
  readonly operation: 'batch' | 'run' | 'all';
  constructor(code: string, operation: 'batch' | 'run' | 'all', options: { cause: unknown }) {
    super(`local D1 transport failure (${code}) during ${operation}; the outcome is unknown`, options);
    this.name = 'LocalD1TransportError';
    this.code = code;
    this.operation = operation;
  }
}

const TRANSPORT_CODES = new Set(['ECONNABORTED', 'ECONNRESET', 'EPIPE', 'UND_ERR_SOCKET', 'UND_ERR_CLOSED', 'UND_ERR_REQ_CONTENT_LENGTH_MISMATCH']);

/// The network error code behind a failed local D1 call, or null if it isn't one.
export function transportCode(error: unknown): string | null {
  const e = error as { code?: string; cause?: { code?: string } } | null;
  const code = e?.cause?.code ?? e?.code;
  if (typeof code === 'string' && TRANSPORT_CODES.has(code)) return code;
  return null;
}

export function classify(error: unknown, operation: 'batch' | 'run' | 'all'): unknown {
  const code = transportCode(error);
  return code === null ? error : new LocalD1TransportError(code, operation, { cause: error });
}

const alive = (pid: number): boolean => {
  try {
    process.kill(pid, 0);
    return true;
  } catch (error) {
    return (error as NodeJS.ErrnoException).code === 'EPERM';
  }
};

export interface D1Lock {
  release(): void;
}

/// Takes the one-instance lock in [dir], waiting up to [waitMs] for a holder to
/// finish. A lock whose process has gone is stale and is taken over.
export async function acquireD1Lock(dir: string, waitMs: number): Promise<D1Lock> {
  mkdirSync(dir, { recursive: true });
  const path = join(dir, 'local-d1.lock');
  const token = randomBytes(8).toString('hex');
  const deadline = Date.now() + waitMs;
  for (;;) {
    try {
      writeFileSync(path, JSON.stringify({ pid: process.pid, token, at: new Date().toISOString() }), { flag: 'wx' });
      break;
    } catch (error) {
      if ((error as NodeJS.ErrnoException).code !== 'EEXIST') throw error;
      let holder = -1;
      try {
        holder = (JSON.parse(readFileSync(path, 'utf8')) as { pid: number }).pid;
      } catch {
        // Unreadable lock: treat as stale.
      }
      if (holder === -1 || !alive(holder)) {
        try {
          unlinkSync(path);
        } catch {
          // Someone else removed it first; retry.
        }
        continue;
      }
      if (Date.now() >= deadline) throw new LocalD1BusyError(holder, path);
      await new Promise((r) => setTimeout(r, 500));
    }
  }
  let released = false;
  const release = () => {
    if (released) return;
    released = true;
    try {
      const current = JSON.parse(readFileSync(path, 'utf8')) as { token?: string };
      if (current.token === token) unlinkSync(path);
    } catch {
      // Already gone.
    }
  };
  process.once('exit', release);
  return { release };
}
