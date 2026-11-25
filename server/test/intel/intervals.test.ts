// G7 statistics: one-sided exact bounds. SYNTHETIC counts only.
// Reference values are closed forms (zero events, all events) or sanity
// brackets, so the tests do not depend on the implementation under test.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import {
  adjustForClusters,
  campaignLowerBound,
  sensitivityRows,
  binomCdf,
  designEffect,
  lowerBound,
  approxLowerBoundDesignEffect,
  maxFailuresForUpperLimit,
  minHitsForLowerFloor,
  samplesForZeroFailures,
  upperBound,
  approxUpperBoundDesignEffect,
} from '../../src/intel/eval/intervals.ts';

const close = (a: number, b: number, eps = 1e-9) => assert.ok(Math.abs(a - b) <= eps, `${a} vs ${b}`);

describe('one-sided exact bounds', () => {
  it('zero events: the closed form 1 - alpha^(1/n)', () => {
    close(upperBound(0, 600), 1 - Math.pow(0.05, 1 / 600));
    assert.ok(upperBound(0, 600) <= 0.005, 'n = 600 with no false positive proves <= 0.5%');
    assert.ok(upperBound(0, 400) > 0.0074 && upperBound(0, 400) < 0.0076, '400 items show only about 0.75%');
  });

  it('all events: the lower bound is alpha^(1/n); the upper bound is 1', () => {
    close(lowerBound(50, 50), Math.pow(0.05, 1 / 50));
    assert.equal(upperBound(50, 50), 1);
    assert.equal(lowerBound(0, 50), 0);
  });

  it('defines the bound: the tail at the bound equals alpha', () => {
    for (const [x, n] of [[1, 100], [3, 200], [10, 100], [30, 400]] as const) {
      close(binomCdf(x, n, upperBound(x, n)), 0.05, 1e-6);
      close(1 - binomCdf(x - 1, n, lowerBound(x, n)), 0.05, 1e-6);
    }
  });

  it('brackets the observed proportion', () => {
    for (const [x, n] of [[1, 100], [16, 100], [250, 1000]] as const) {
      assert.ok(lowerBound(x, n) < x / n && x / n < upperBound(x, n));
    }
  });

  it('is one-sided: more confident than the same bound taken from a two-sided 95% interval', () => {
    // A two-sided 95% interval uses alpha/2 per tail, so its upper bound is looser.
    assert.ok(upperBound(0, 600, 0.05) < upperBound(0, 600, 0.025));
  });

  it('is monotone in the evidence', () => {
    assert.ok(upperBound(1, 600) > upperBound(0, 600));
    assert.ok(upperBound(0, 1200) < upperBound(0, 600));
    assert.ok(lowerBound(20, 100) > lowerBound(16, 100));
  });

  it('is stable for large n', () => {
    const u = upperBound(0, 150_000);
    assert.ok(Number.isFinite(u) && u > 0 && u < 1e-4);
    const l = lowerBound(75_000, 150_000);
    assert.ok(l > 0.49 && l < 0.5);
  });

  it('rejects invalid counts', () => {
    assert.throws(() => upperBound(-1, 10), RangeError);
    assert.throws(() => upperBound(11, 10), RangeError);
    assert.throws(() => lowerBound(1, 0), RangeError);
    assert.throws(() => upperBound(1.5, 10), RangeError);
    assert.throws(() => upperBound(0, 10, 0.9), RangeError);
  });
});

describe('sample sizes', () => {
  it('zero failures: 598 items prove <= 0.5%, so 600 suffices and 400 does not', () => {
    assert.equal(samplesForZeroFailures(0.005), 598);
    assert.ok(upperBound(0, 598) <= 0.005 && upperBound(0, 597) > 0.005);
  });

  it('failures allowed at a given n', () => {
    assert.equal(maxFailuresForUpperLimit(600, 0.005), 0);
    assert.equal(maxFailuresForUpperLimit(1000, 0.005), 1);
  });

  it('hits needed for a lower floor', () => {
    assert.equal(minHitsForLowerFloor(100, 0.1), 16);
    assert.equal(minHitsForLowerFloor(200, 0.1), 28);
    assert.equal(minHitsForLowerFloor(5, 0.99), -1);
  });
});

describe('dependence (clusters)', () => {
  it('design effect grows with cluster size and correlation', () => {
    assert.equal(designEffect(1, 0.9), 1);
    assert.equal(designEffect(3, 0.5), 2);
    assert.throws(() => designEffect(0.5, 0.1), RangeError);
  });

  it('rounds conservatively', () => {
    const up = adjustForClusters(1, 600, 2, 'upper');
    assert.deepEqual([up.nEff, up.xEff], [300, 1], 'a fractional failure count rounds up');
    const lo = adjustForClusters(17, 100, 3, 'lower');
    assert.deepEqual([lo.nEff, lo.xEff], [33, 5], 'a fractional hit count rounds down');
  });

  it('dependence never makes a claim stronger', () => {
    assert.ok(approxUpperBoundDesignEffect(0, 600, 2) > upperBound(0, 600));
    assert.ok(approxLowerBoundDesignEffect(16, 100, 2) < lowerBound(16, 100));
    close(approxUpperBoundDesignEffect(0, 600, 1), upperBound(0, 600));
  });

  it('half the effective sample doubles the sample size needed', () => {
    assert.ok(approxUpperBoundDesignEffect(0, 2 * samplesForZeroFailures(0.005), 2) <= 0.005);
  });
});

describe('campaign level and sensitivity (round 10)', () => {
  it('the campaign-level bound is the exact bound on campaign counts', () => {
    close(campaignLowerBound(10, 50), lowerBound(10, 50));
    assert.ok(campaignLowerBound(6, 25) >= 0.1 && campaignLowerBound(5, 25) < 0.1);
  });

  it('a sensitivity table needs more hits as the assumed correlation grows, never fewer', () => {
    const rows = sensitivityRows(100, [0.1], [3], [0, 0.1, 0.3, 0.5, 1]);
    const hits = rows.map((r) => r.hitsNeeded[0] as number);
    for (let i = 1; i < hits.length; i += 1) assert.ok((hits[i] as number) >= (hits[i - 1] as number));
    assert.equal(rows[0]?.deff, 1);
    assert.equal(hits[0], 16, 'rho = 0 reduces to the independent exact case');
  });

  it('the design-effect names say they are approximations', () => {
    // Guard against re-labelling: no export may call an adjusted bound exact.
    assert.equal(typeof approxUpperBoundDesignEffect, 'function');
    assert.equal(typeof approxLowerBoundDesignEffect, 'function');
  });
});
