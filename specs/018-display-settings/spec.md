# Feature Specification: Display and text size (S13)

**Feature Branch**: `018-display-settings`
**Created**: 2026-12-28
**Owner**: Rojeh Safieh
**Status**: Ready for review
**Covers**: FR-36 (PRD Amendment 010), US-15, screen S13 (reached from S01),
NFR-08 and NFR-09 (accessibility), NFR-14 (numbers left to right).
**Constitution**: Principles I, II, V, VI, VII.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Read the app comfortably (Priority: P1)

An older user, or one with weak eyesight, opens "Display and text size" from Home. They
pick "Larger" text and "Dark" mode. The whole app changes at once, not only this
screen, and a preview shows how text and a button look.

**Independent Test**: choose "Larger" and "Dark"; the screen and Home are dark and the
text is 1.5 times the device size.

**Acceptance Scenarios**:

1. **Given** the defaults, **When** the user chooses dark, **Then** every screen uses
   the dark palette at once.
2. **Given** the device is set to 120% text, **When** the user chooses "Larger" (x1.5),
   **Then** the app text is 180%.
3. **Given** the device is set to 160% text, **When** the user chooses "Larger", **Then**
   the app text stops at 200%, and the screen says the app's largest size is twice the
   normal one.

### User Story 2 - The choice stays (Priority: P1)

After closing and opening the app, the choices are still in force from the first frame,
with no flash of the wrong look.

### User Story 3 - Go back (Priority: P2)

"Back to the device settings" restores "follow the device" and "standard" together. It
is disabled while both are already the defaults.

## Edge Cases

- An unknown or edited stored code falls back to the default for that choice only.
- If the phone cannot store the choice, it still applies until the app closes.
- A device text size below 85% is raised to 85%; the app never goes above 200%.
- The language switch (FR-29) and these choices are independent.

## Requirements *(mandatory)*

- **R1**: the choice applies to the whole app, not one screen.
- **R2**: only two short codes are stored (display mode, text size). No content.
- **R3**: the text scale is the device scale times the choice, held between 0.85 and 2.0,
  the range the screens are tested in.
- **R4**: both palettes meet WCAG AA (4.5:1) for every text and background pair used.
- **R5**: Hebrew (default) and English; every option is at least 48 px tall; no overflow
  at the largest size, in light or in dark.

## Success Criteria

- **SC-1**: unit tests cover the codes, the scale rule at both ends, the store and the
  controller (including a failing store).
- **SC-2**: contrast tests measure the light and the dark theme the app ships.
- **SC-3**: widget tests run on the real app root and cover applying, restarting,
  resetting, English, the preview, 48 px targets, and Home and S13 at 200% in both modes.
