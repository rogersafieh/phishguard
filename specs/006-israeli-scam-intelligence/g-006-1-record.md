# G-006-1 record: governance approval for milestone 006

**Recorded 2026-11-26 (round 13), on the owner's decision.** This record states what
was decided, how each correction was applied, and the consistency check the owner
asked for before recording the gate.

## 1. What G-006-1 is, and is not

**Is:** approval of PRD Amendment 004 and constitution v2.4.0, **subject to the
corrections below (applied)**, with D-006-1 to D-006-5 answered, under the Principle
VIII reading the owner ruled in round 12 (Reading 1; constitution v2.3.2, commit
`8d8c713`). It **permits local implementation and synthetic testing of the Feature
006 engine**, on a new local branch `006-israeli-scam-intelligence`.

**Is not:** completion of T442 (pending, and required before academic submission);
approval of any domain or channel-scope record; approval of any genuine rule;
permission to ship or expose FR-26 (G-006-5); completion of G-006-2 to G-006-6 (all
pending); permission to commit the engine before its review (G-006-2).

## 2. Corrections and where they were applied

| Owner correction | Applied in |
|---|---|
| G-006-1 must permit local engine implementation and synthetic testing; G-006-2 is the subsequent review gate (circular dependency removed) | spec status; plan §8; tasks (Gates, Phase 1) |
| Separate development, rule-admission and final held-out datasets; never tune on the final set | PRD §4; spec Success Criteria; plan §6; tasks T640 to T642; constitution FR-26 item 9 |
| Dependence between legitimate messages (same template or organisation); no exact independent-sample bound where independence is unsupported | PRD §4; spec SC-26-2; plan §6 |
| Recognition of documented campaigns separate from generalisation to unseen campaigns | spec SC-26-3a and 3b; plan §6; tasks T642 |
| Prohibited-word contradiction fixed: unsupported verdicts prohibited; accurate negations and attributed source descriptions permitted | PRD rule 4; spec FR-26-04 and User Story 2; constitution FR-26 item 2 |
| Empty, expired, invalid or unsupported pack gives an unavailable or coverage-limitation state, never an ordinary no-match; an empty pack cannot satisfy effectiveness or release criteria | PRD rule 5 and §4; spec FR-26-12, User Story 3, SC-26-7; plan §5; constitution FR-26 item 5 |
| Unsupported generalisations about how often threat lists miss Israeli scams removed | PRD §1; spec Context and User Story 1; [proposal.md](proposal.md) marked as containing removed claims |
| D-006-1 to D-006-5 and the 300 ms target | spec "Owner decisions"; PRD §2 to §4 |
| O-1 to O-5, with owned versus authorised-third-party hosts distinguished | [ownership-evidence-proposal.md](ownership-evidence-proposal.md) §4 and §8 |
| Tier C excluded from the first release, preserved for the future | PRD tier table; spec FR-26-03; plan §4; constitution FR-26 item 2 |
| Constitution v2.4.0 applied | `.specify/memory/constitution.md` (Sync Impact Report, Principles V and VIII, FR-26 constraint) |

## 3. Consistency review (complete spec and plan against the approval packet and these corrections)

Method: every requirement-bearing statement in the revised PRD amendment, spec and
plan was traced to the reviewed packet (the 2026-11-25 text), an owner correction
or decision above, or a stated engineering consequence. **No requirement was found
that is beyond those**, with the following items **reported** because they change or
add something the packet did not say:

| # | Item | Status |
|---|---|---|
| 1 | **Plan §3 said "Unicode NFKC".** Dart has no built-in normaliser and no new dependency is approved. The engine implements a **documented subset of compatibility folding**, pinned by a golden test, and says so | **Reported deviation**; plan §3 amended; owner may prefer a vendored full NFKC later |
| 2 | **Tier A artefacts:** the packet listed "a payment destination" among them. No defined, matchable format for one exists, so the revised text lists hostnames, phone numbers and exact published phrases | **Reported narrowing**; a payment-destination artefact needs its own definition before it is added |
| 3 | The 180-day review-due cap (O-3) is applied to **rules** as well as E1 and E2 records. It equals the packet's proposed 6 months for tier B, and is looser than the proposed 3 months for tier A (a policy for the owner at admission, not enforced by the engine) | Consistent; **reported** |
| 4 | The engine is **generic**: all Israel-specific knowledge (lexicons, artefacts, phrases) is in the pack, with provenance. The packet's feature list (claimed body, demand, payment instrument) is therefore expressed as **sourced lexicons**, not engine code | Restructuring, not a new requirement |
| 5 | **Engine bounds** (20,000 code units; 500 rules; 64 candidates; and so on) are implementation parameters needed for "bounded and safe" processing | Implementation detail, tested |
| 6 | FR-26-18 (hidden until release) restates Principle VIII and the owner's instruction | Consistent |
| 7 | A tier B rule must contain at least one **sourced** condition (lexicon, phrase or artefact): it states the owner's "generic urgency, payment requests or link presence are not documented evidence" as a validation rule | Consistent |
| 8 | Real-world coverage: the packet's claims about list misses are removed; nothing replaces them | Consistent |

**Contradictions found in the packet and resolved by the corrections above:** the
circular G-006-1 / G-006-2 dependency; the prohibited-word list versus the mandatory
disclaimers; "one legitimate set" versus three datasets; "598 independent messages"
versus dependent messages from one template; a "no match" result available for an
empty pack. **No unresolved material contradiction remains.**
