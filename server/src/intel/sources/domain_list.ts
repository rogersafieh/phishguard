// A strict parser for plain-text domain lists (security review S8, S6).
//
// FORMAT (synthetic fixtures; a real source's exact format is confirmed at G6)
//   # comment
//   # published-at: 2026-11-25T10:00:00Z        optional; the SOURCE's own time
//   evil.example.com
//   other.example.net<TAB>source category text  optional verbatim category
//
// CATEGORY IS NULLABLE (owner instruction, 2026-11-25). A source that publishes
// no category (CERT Polska's lists carry none) yields `category: null`. A category
// is never invented, and never filled from our own wording.
//
// REJECTION, NOT REPAIR
// ---------------------
// An entry is accepted only if it is already a canonical hostname that the
// server validator accepts (hostname-vectors.v2.json server rules). Anything
// else — uppercase, Unicode, an IP literal, a public suffix such as `co.il` or
// `github.io` — is rejected and counted, never "fixed": a feed that needs
// repairing is a feed whose meaning we would be guessing. A public suffix is
// rejected because it would accuse every tenant beneath it (S6).
//
// An over-long line is a STRUCTURAL fault (the whole fetch fails); a rejected
// entry is a parse error that only fails the fetch above ε (plan §4.7).

import { validateHostname } from '../hostname/validate.ts';
import type { MatchType } from '../types.ts';

export interface FeedEntry {
  readonly matchType: MatchType;
  readonly value: string;
  /// Verbatim from the source, or null when the source publishes none.
  readonly category: string | null;
  readonly listedAt: number | null;
}

export type ParsedFeed =
  | {
      readonly ok: true;
      readonly entries: readonly FeedEntry[];
      readonly entryLines: number;
      readonly rejected: number;
      readonly sourcePublishedAt: number | null;
    }
  | { readonly ok: false; readonly code: 'line_too_long' | 'too_many_entries' | 'not_utf8' };

export interface DomainListOptions {
  readonly matchType: MatchType;
  readonly defaultCategory: string | null;
  readonly maxLineLength: number;
  readonly maxEntries: number;
  /// The SOURCE's own listing time per entry (domain → epoch ms), from a source
  /// that publishes it separately (CERT Polska's JSON). Entries absent from the
  /// map get `listedAt: null`: a time is never invented, and our download time
  /// is never used as one.
  readonly listedAt?: ReadonlyMap<string, number>;
}

const PUBLISHED_AT = /^#\s*published-at:\s*(\S+)\s*$/i;
const MAX_CATEGORY_LENGTH = 200;

export function parseDomainList(bytes: Uint8Array, options: DomainListOptions): ParsedFeed {
  let text: string;
  try {
    text = new TextDecoder('utf-8', { fatal: true, ignoreBOM: false }).decode(bytes);
  } catch {
    return { ok: false, code: 'not_utf8' };
  }

  const byKey = new Map<string, FeedEntry>();
  let entryLines = 0;
  let rejected = 0;
  let sourcePublishedAt: number | null = null;

  for (const rawLine of text.split('\n')) {
    const line = rawLine.endsWith('\r') ? rawLine.slice(0, -1) : rawLine;
    if (line.length > options.maxLineLength) return { ok: false, code: 'line_too_long' };
    if (line.trim() === '') continue;
    if (line.startsWith('#')) {
      const published = PUBLISHED_AT.exec(line);
      if (published?.[1] !== undefined) {
        const at = Date.parse(published[1]);
        if (Number.isFinite(at)) sourcePublishedAt = at;
      }
      continue;
    }

    entryLines += 1;
    if (entryLines > options.maxEntries) return { ok: false, code: 'too_many_entries' };

    const tab = line.indexOf('\t');
    const value = tab === -1 ? line : line.slice(0, tab);
    const explicitCategory = tab === -1 ? null : line.slice(tab + 1);
    const category = explicitCategory ?? options.defaultCategory;

    const validation = validateHostname(value);
    if (
      validation.outcome !== 'accepted' ||
      (category !== null &&
        (category.length === 0 || category.length > MAX_CATEGORY_LENGTH || /[\u0000-\u001f\u007f]/.test(category)))
    ) {
      rejected += 1;
      continue;
    }
    const key = `${options.matchType}\u0000${value}`;
    if (!byKey.has(key)) {
      byKey.set(key, { matchType: options.matchType, value, category, listedAt: options.listedAt?.get(value) ?? null });
    }
  }

  return { ok: true, entries: [...byKey.values()], entryLines, rejected, sourcePublishedAt };
}
