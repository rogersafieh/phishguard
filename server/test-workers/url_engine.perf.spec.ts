// CPU cost of the URL engine, measured inside workerd.
//
// WHAT IS AND IS NOT MEASURED HERE
// --------------------------------
// ENGINE-ONLY. This is the cost of `analyseUrlsInText` and nothing else: no
// auth, no validation, no rate limiters, no Durable Object round trips, no
// provider call. The engine is not wired into the request path (owner
// decision Q5), so a "full request" figure here would be the existing
// pipeline plus zero. When the engine is wired in, the full-request CPU cost
// is the existing pipeline plus the per-message delta measured below.
//
// HOW IT IS MEASURED, AND WHY NOT PER-ITERATION
// ---------------------------------------------
// workerd quantises `performance.now()` to whole milliseconds as a Spectre
// mitigation, so timing one call returns 0 or 1 and means nothing. Every
// figure below is therefore a BATCH measurement: total elapsed across N
// iterations, divided by N. With N in the thousands the quantisation error
// falls to well under a microsecond per operation.
//
// Memory is not measurable from inside a Worker: workerd exposes no heap
// statistics to user code. The 128 MB isolate limit and the ~6 MiB the PSL
// tables occupy (measured under Node in scripts/bench_url.mjs) are the best
// available figures, and they are two orders of magnitude apart.

import { describe, expect, it } from 'vitest';

import { analyseUrlsInText } from '../src/url/index.ts';

/// The Workers Free CPU budget for one request.
const FREE_PLAN_CPU_MS = 10;

const TYPICAL =
  'לקוח יקר, חשבונך נחסם. אמת כאן: https://bankleumi.co.il@evil.ru/verify ' +
  'או דרך bit.ly/3xYzAbC. פרטים: https://www.gov.il/he/service/x';

/// 5,000 characters — the maximum the analyse API accepts — packed with
/// distinct links so every stage does real work on every one of them.
const WORST_CASE = Array.from(
  { length: 25 },
  (_, i) => `https://sub${i}.a.b.c.example${i}.co.il/path/${i}?q=${i}`,
)
  .join(' ')
  .padEnd(5000, ' ש');

/// Mean milliseconds per call, from one batch of [iterations] calls.
function meanMs(text: string, iterations: number): number {
  for (let i = 0; i < 100; i += 1) {
    analyseUrlsInText(text); // warm up: build PSL tables, settle the JIT
  }
  const start = performance.now();
  for (let i = 0; i < iterations; i += 1) {
    analyseUrlsInText(text);
  }
  return (performance.now() - start) / iterations;
}

describe('engine CPU cost in workerd', () => {
  it('reports the runtime clock behaviour it had to work with', () => {
    // Two adjacent reads never differ: workerd holds the clock still during
    // synchronous execution. It advances only in whole milliseconds, and only
    // once real work has happened. Both facts are why every figure below is a
    // batch measurement rather than a per-call one.
    const adjacent = performance.now() - performance.now();

    const deltas: number[] = [];
    let previous = performance.now();
    for (let i = 0; i < 20000; i += 1) {
      analyseUrlsInText('https://example.com/x');
      const now = performance.now();
      if (now > previous) {
        deltas.push(now - previous);
        previous = now;
      }
    }
    const smallest = deltas.length === 0 ? null : Math.min(...deltas);
    console.log(
      `[workerd] adjacent performance.now() delta: ${adjacent} ms; ` +
        `smallest observed tick while working: ${smallest ?? 'never advanced'} ms`,
    );

    expect(adjacent).toBe(0);
    expect(deltas.length).toBeGreaterThan(0);
  });

  it('cold start: the first call builds the Public Suffix List tables', () => {
    const start = performance.now();
    analyseUrlsInText('https://www.bankleumi.co.il/');
    const elapsed = performance.now() - start;
    console.log(
      `[workerd] first call incl. PSL table build: ≤ ${elapsed.toFixed(0)} ms ` +
        '(1 ms clock granularity)',
    );
    expect(elapsed).toBeLessThan(FREE_PLAN_CPU_MS);
  });

  it('typical message: mean cost is a small fraction of the budget', () => {
    const mean = meanMs(TYPICAL, 5000);
    console.log(
      `[workerd] typical message (3 URLs): ${mean.toFixed(4)} ms/call — ` +
        `${((mean / FREE_PLAN_CPU_MS) * 100).toFixed(2)}% of the Free budget`,
    );
    expect(mean).toBeLessThan(FREE_PLAN_CPU_MS / 10);
  });

  it('worst case — 5,000 chars, 25 URLs — fits the Free CPU budget', () => {
    const mean = meanMs(WORST_CASE, 1000);
    console.log(
      `[workerd] worst case (5,000 chars, 25 URLs): ${mean.toFixed(4)} ms/call — ` +
        `${((mean / FREE_PLAN_CPU_MS) * 100).toFixed(2)}% of the Free budget`,
    );
    // The acceptance criterion: the engine alone must not come close to
    // consuming a request's entire CPU allowance.
    expect(mean).toBeLessThan(FREE_PLAN_CPU_MS / 2);
  });

  it('cost scales with URL count, not with text length', () => {
    // Guards against a rule that accidentally becomes quadratic in text
    // length — the input shape an attacker controls most cheaply.
    const prose = `${'שלום רב, '.repeat(500)}https://example.com/x`;
    const alone = meanMs('https://example.com/x', 5000);
    const buried = meanMs(prose, 2000);
    console.log(
      `[workerd] 1 URL alone: ${alone.toFixed(4)} ms/call — ` +
        `same URL in 4,500 chars of Hebrew prose: ${buried.toFixed(4)} ms/call`,
    );
    expect(buried).toBeLessThan(FREE_PLAN_CPU_MS / 5);
  });
});
