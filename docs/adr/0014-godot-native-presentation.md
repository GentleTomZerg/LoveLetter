# Godot client presentation: a native director over pure state

The Godot client renders 2D layered cards with pseudo-depth on an "oxblood & gold" court table — not a 3D table — and keeps two layers strictly apart:

- **Pure GDScript holds the correctness contract**: a 1:1 port of `buildView`/`reduceView` semantics, log→moment grouping, the held-draw ledger, and localized log formatting. It is headless-testable and verified by fixtures generated from the TypeScript server.
- **A `TableDirector` node owns presentation**: it queues reusable moment scenes (`.tscn` pieces with authored `AnimationPlayer` timelines; target-dependent flights computed with `Tween`/`Path2D`) and `await`s each moment's `finished` signal before the next. Moment durations stay inside the ADR-0011 robot narration slot (~0.6–1.5s per moment, worst moment ≤ the slot floor).

The web client's `story.ts`/`scenes.ts` state machine is **not** ported: it is a DOM-era sequencer that exists because the browser has no animation runtime. Its correctness outcomes are kept (held draws until their scene plays, moments never reordered, pacing bound); its staging machinery is replaced by Godot's animation runtime. Authoring is hybrid: `.tscn` scenes built in the Godot editor for reusable visual pieces and moment choreography, GDScript for logic and dynamic layout.

Reduced motion (an in-app toggle) and click/Space skip are the same director switch: finish the current moment instantly, releasing held draws immediately.

## Considered Options

1. **True 3D table** (perspective camera, 3D card meshes, lighting, physics) — rejected: large cost in camera, lighting, and text readability for a turn-based game whose "real card game" feel comes from composition, shadows, easing, and crisp card faces.
2. **Literal port of the Story state machine** — rejected: it re-implements sequencing the engine already provides; the contract carries over, the DOM machinery does not.
3. **Code-first UI** (whole scene tree built at runtime in GDScript) — rejected as the default: `.tscn` prefabs + a `Theme` resource are idiomatic Godot and better for authored motion; GDScript still owns logic and dynamic layout.

## Consequences

- A Godot client change to moment durations must re-check the server's `NARRATION_SLOT_MS` / `ADVANCE_SLOT_MS` floors, same as the web client (ADR-0011).
- Card faces stay the existing baked-English PNGs, so card ability text cannot be localized in the Godot client without new faces; the UI/log text itself is code-based (ADR-0004/0005).
- Card art license status is unchanged (private/LAN only) until the art is verified or replaced.

Status: accepted. Source: grilling session (2026-12-25), DESIGN.md decisions G4–G6, G8, G10–G12, G16; spec `.scratch/love-letter-godot/`.
