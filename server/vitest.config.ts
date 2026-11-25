// Runs a subset of the test suite inside the real Cloudflare Workers runtime
// (workerd), not Node.
//
// WHY THIS EXISTS (T335)
// ----------------------
// The URL engine's correctness rests on behaviour it does NOT implement
// itself: IDNA conversion, host canonicalisation and Unicode property escapes
// all come from the runtime's `URL` and `RegExp`. The Node suite therefore
// proves that *Node* does the right thing, which is not the claim that
// matters. These tests re-run the same corpus where the code will actually
// execute.
//
// Deliberately configured with explicit miniflare options rather than from
// wrangler.toml: the engine needs no bindings, and pulling in the Durable
// Object bindings would make a pure-function test depend on migrations.
//
// `@cloudflare/vitest-pool-workers` 0.23 exposes a Vite plugin
// (`cloudflareTest`) rather than the older `defineWorkersConfig` helper from
// the removed `/config` subpath.
//
// Run: npm run test:workers

import { cloudflareTest } from '@cloudflare/vitest-pool-workers';
import { defineConfig } from 'vitest/config';

export default defineConfig({
  plugins: [
    cloudflareTest({
      miniflare: {
        // wrangler.toml pins 2026-11-17, but the workerd binary installed
        // with this toolchain (1.20260815.1) refuses any date after
        // 2026-08-22. The behaviour under test — URL parsing, IDNA, Unicode
        // property escapes, plain string work — is not gated by compatibility
        // flags, so the older date still exercises the real runtime.
        // Re-pin to the deployed date when the toolchain is next updated
        // (tracked as a residual item in specs/003-url-verification/spec.md).
        compatibilityDate: '2026-08-22',
        compatibilityFlags: ['nodejs_compat'],
        // Feature 005 (T532, plan A14): a LOCAL, in-memory D1 database for
        // the intel store's integrity checks. Test-only; it is not in
        // wrangler.toml and nothing is deployed.
        d1Databases: ['INTEL_TEST_DB'],
      },
    }),
  ],
  test: {
    include: ['test-workers/**/*.spec.ts'],
  },
});
