# Implementation Plan: Scam types guide (S10)

**Branch**: `015-scam-guide` | **Date**: 2026-12-23 | **Spec**: [spec.md](spec.md)

## Summary

Static, offline content: a constant list of scam types in the domain layer, a list
screen and a detail screen, with links into the quiz (013) and help (014).

## Technical Context

- **Dependencies**: none new. Reuses `LocalizedText` from feature 013.
- **Storage**: none.

## Constitution Check

| Principle | Status |
|---|---|
| I. PRD traceability | FR-33 via PRD Amendment 009 |
| II. Privacy first | No input, no network, nothing stored |
| IV. No false certainty | Signs and steps only; tested for "safe" wording |
| V. Hebrew first, accessible | Hebrew default, English, guideline tests |
| VIII. Scope | Added to VIII by constitution v2.8.0 |

## Design

- `lib/domain/guide/scam_type.dart` and `scam_types.dart`.
- `lib/features/guide/scam_guide_screen.dart` (S10) and `scam_type_screen.dart` (S10a).
- Routes `/guide` and `/guide/:id`; Home entry in "Learn and get help".

## Complexity Tracking

None.
