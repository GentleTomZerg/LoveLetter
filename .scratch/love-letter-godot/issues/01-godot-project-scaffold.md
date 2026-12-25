# 1 — Godot project scaffold

**Effort:** love-letter-godot

**What to build:** the `packages/client-godot/` Godot 4.x project, its assets,
theme skeleton, and the zero-addon headless test runner.

**Blocked by:** none

**Status:** resolved

## Scope

- Prerequisite: Godot 4.x stable installed (`brew install --cask godot`,
  binary at `/Applications/Godot.app/Contents/MacOS/Godot`).
- Create `packages/client-godot/` with `project.godot`: base viewport
  1920×1080, stretch mode `canvas_items`, landscape 16:9, macOS desktop
  target; `.gitignore` entries for `.godot/` and export `builds/`.
- Copy the existing rank-keyed card PNGs from
  `packages/client/public/cards/` into `assets/cards/` (1.png–8.png,
  back-deep.png, back-light.png, logo.png); no edits to the art.
- Bundle OFL fonts (display calligraphic/serif + clean readable HUD face)
  and a `theme/` skeleton (`Theme` resource) establishing the "oxblood & gold
  court table" palette (burgundy/walnut, gold, parchment, wax-seal red).
- Minimal headless test runner `tests/run.gd` (assert helper, test discovery,
  non-zero exit on failure) and a README dev-command note for the CLI path.
- Verify: `godot --headless --path packages/client-godot --import` clean;
  runner executes a trivial test and exits 0; project opens in the editor.

## Tests

- Headless runner passes its sample test and fails loudly on a bad assert.
- Project imports and runs headless with zero errors.

## Comments

- **2026-12-25** — implemented on branch `main`: Godot 4.8 project scaffold, card art + OFL fonts bundled (with licenses), oxblood & gold `Theme` + palette, zero-addon headless runner + 12 passing tests (71 assertions). Verified `--import` clean, runner exits 1 on a deliberate bad assert, full `npm test`/`npm run typecheck` still pass.
