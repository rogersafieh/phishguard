// Candidate keys for one validated hostname (spec §5, FR-25.12, S7).
//
// A listing matches only within the scope its source defines:
//   exact_host X            matches X only;
//   domain_and_subdomains X matches X and anything below X.
// So for host `a.b.evil.example` (registrable `evil.example`) the candidates
// are exact_host(a.b.evil.example) plus domain_and_subdomains for
// a.b.evil.example, b.evil.example and evil.example — UPWARD ONLY, stopping at
// the registrable domain. A listing is never promoted to a parent or sibling,
// and nothing above the registrable domain (a public suffix) is ever a
// candidate.
//
// There is no cap on the number of candidates: dropping one to fit a limit
// would be a silent false negative (plan §3.4).

import type { MatchType } from '../types.ts';

export interface Candidate {
  readonly matchType: MatchType;
  readonly value: string;
}

export function candidatesFor(hostname: string, registrableDomain: string): Candidate[] {
  if (hostname !== registrableDomain && !hostname.endsWith(`.${registrableDomain}`)) {
    throw new Error('hostname is not within its registrable domain');
  }
  const candidates: Candidate[] = [{ matchType: 'exact_host', value: hostname }];
  let current = hostname;
  for (;;) {
    candidates.push({ matchType: 'domain_and_subdomains', value: current });
    if (current === registrableDomain) break;
    current = current.slice(current.indexOf('.') + 1);
  }
  return candidates;
}
