// Isolated local evaluation storage (Feature 005, local-first staging).
//
// Live threat indicators and evaluation databases MUST NOT be committed (owner
// instruction, 2026-11-25). So the evaluation tools refuse any directory
// inside a git work tree, and default to a per-user directory outside it:
//   Windows: %LOCALAPPDATA%\phishguard-eval\<source>
//   other:   $XDG_DATA_HOME or ~/.local/share, then phishguard-eval/<source>
// Override with PHISHGUARD_EVAL_DIR (still refused inside a work tree).

import { existsSync, mkdirSync } from 'node:fs';
import { homedir } from 'node:os';
import { dirname, join, resolve } from 'node:path';

export class StorageRefusedError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'StorageRefusedError';
  }
}

/// The git work tree containing [dir], or null. Walks up looking for `.git`.
export function enclosingWorkTree(dir: string): string | null {
  let current = resolve(dir);
  for (;;) {
    if (existsSync(join(current, '.git'))) return current;
    const parent = dirname(current);
    if (parent === current) return null;
    current = parent;
  }
}

export function defaultEvalRoot(env: NodeJS.ProcessEnv = process.env): string {
  if (env.PHISHGUARD_EVAL_DIR) return resolve(env.PHISHGUARD_EVAL_DIR);
  if (process.platform === 'win32' && env.LOCALAPPDATA) return join(env.LOCALAPPDATA, 'phishguard-eval');
  return join(env.XDG_DATA_HOME ?? join(homedir(), '.local', 'share'), 'phishguard-eval');
}

/// Resolves and creates the evaluation directory for [sourceId]. Throws
/// StorageRefusedError if it would fall inside a git work tree.
export function evalDir(sourceId: string, root: string = defaultEvalRoot()): string {
  if (!/^[a-z0-9-]+$/.test(sourceId)) throw new StorageRefusedError('invalid source id');
  const dir = resolve(root, sourceId);
  const tree = enclosingWorkTree(dir);
  if (tree !== null) {
    throw new StorageRefusedError(`refusing evaluation storage inside the git work tree ${tree}`);
  }
  mkdirSync(dir, { recursive: true });
  return dir;
}
