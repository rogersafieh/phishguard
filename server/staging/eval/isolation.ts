// Credential and configuration isolation for the staging evaluation
// (owner instruction, 2026-11-25: "the unexpected loading of .dev.vars is
// unacceptable").
//
// What went wrong. wrangler 4.165.0 resolves `.dev.vars` NEXT TO THE CONFIG
// FILE, and treats an EMPTY `envFiles` list as "unset" (getVarsForDev tests
// `!envFiles?.length`), so `envFiles: []` did not stop the lookup. The
// application's server/.dev.vars was loaded into the local proxy.
//
// Three independent layers now, any one of which would have been enough:
//   1. A DEDICATED DIRECTORY (staging/env/) holds the staging wrangler config.
//      It contains no .dev.vars, no .env, and a test asserts that it never will.
//   2. An EXPLICIT staging env file (staging/env/staging.env, empty). A non-empty
//      `envFiles` list switches wrangler's .dev.vars lookup off, and the only
//      file it then reads is this one.
//   3. A RESTRICTED PROCESS ENVIRONMENT. The evaluation entry points drop every
//      variable that is not on an allow-list, so nothing inherited from the
//      operator's shell (API tokens, CLOUDFLARE_*, WRANGLER_*) can reach
//      wrangler, miniflare or workerd.
// And one runtime check: after the proxy opens, its bindings must be EXACTLY
// the declared set, or the store refuses to open.
//
// No secret value is ever printed, copied or logged by anything in here.

import { fileURLToPath } from 'node:url';

/// The staging config's own declared bindings: the local D1 database, and the
/// public synthetic HMAC key for the local-only Worker (not used by evaluation).
export const STAGING_BINDINGS: readonly string[] = ['INTEL_LOCAL_DB', 'INTEL_LOCAL_HMAC_KEY_HEX'];

export const STAGING_ENV_DIR = fileURLToPath(new URL('../env/', import.meta.url));
export const STAGING_CONFIG = fileURLToPath(new URL('../env/wrangler.toml', import.meta.url));
export const STAGING_ENV_FILE = fileURLToPath(new URL('../env/staging.env', import.meta.url));

/// Variables an evaluation process may keep. Everything else is dropped.
/// These are what Node, workerd and Windows need to run and to find the
/// per-user evaluation directory; none of them carries a credential.
const ALLOWED_NAMES: readonly string[] = [
  'PATH', 'PATHEXT', 'COMSPEC', 'OS', 'WINDIR', 'SYSTEMROOT', 'SYSTEMDRIVE',
  'TEMP', 'TMP', 'TMPDIR', 'LOCALAPPDATA', 'APPDATA', 'USERPROFILE', 'HOME',
  'HOMEDRIVE', 'HOMEPATH', 'PROGRAMDATA', 'PROGRAMFILES', 'PROGRAMFILES(X86)',
  'COMMONPROGRAMFILES', 'COMMONPROGRAMFILES(X86)', 'COMMONPROGRAMW6432', 'PROGRAMW6432',
  'PROCESSOR_ARCHITECTURE', 'NUMBER_OF_PROCESSORS', 'PROCESSOR_IDENTIFIER',
  'TZ', 'LANG', 'LC_ALL', 'XDG_DATA_HOME', 'PHISHGUARD_EVAL_DIR',
];

/// Names that must NEVER pass even if a future edit adds a prefix rule.
const FORBIDDEN = /^(CLOUDFLARE_|WRANGLER_|CF_|ANTHROPIC_|API_|.*(TOKEN|SECRET|PASSWORD|PASSWD|CREDENTIAL|API_?KEY)).*$/i;

const allowed = new Set(ALLOWED_NAMES.map((n) => n.toUpperCase()));

/// A copy of [env] holding only allow-listed, non-credential-looking names.
export function restrictedEnvironment(env: NodeJS.ProcessEnv): NodeJS.ProcessEnv {
  const out: NodeJS.ProcessEnv = {};
  for (const [name, value] of Object.entries(env)) {
    if (value === undefined) continue;
    if (!allowed.has(name.toUpperCase())) continue;
    if (FORBIDDEN.test(name)) continue;
    out[name] = value;
  }
  return out;
}

/// The names that [restrictedEnvironment] would drop. Names only, never values.
export function droppedNames(env: NodeJS.ProcessEnv): string[] {
  const kept = restrictedEnvironment(env);
  return Object.keys(env).filter((n) => !(n in kept)).sort();
}

/// Restricts THIS process's environment in place, before any wrangler or
/// miniflare code runs. Returns the dropped names (never values). Call it first
/// thing in an evaluation entry point.
export function enterRestrictedEnvironment(env: NodeJS.ProcessEnv = process.env): string[] {
  const dropped = droppedNames(env);
  for (const name of dropped) delete env[name];
  return dropped;
}

export class ForeignBindingError extends Error {
  readonly names: string[];
  constructor(names: string[]) {
    super(`the staging proxy exposes bindings that the staging config does not declare: ${names.join(', ')}`);
    this.name = 'ForeignBindingError';
    this.names = names;
  }
}

/// Throws if [bindingNames] contains anything the staging config did not
/// declare. Compares NAMES only; a value is never read.
export function assertOnlyStagingBindings(bindingNames: readonly string[], declared: readonly string[] = STAGING_BINDINGS): void {
  const extra = bindingNames.filter((n) => !declared.includes(n));
  if (extra.length > 0) throw new ForeignBindingError(extra.sort());
  const missing = declared.filter((n) => !bindingNames.includes(n));
  if (missing.length > 0) throw new Error(`the staging proxy lacks declared bindings: ${missing.join(', ')}`);
}
