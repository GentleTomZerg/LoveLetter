## The "oxblood & gold court table" palette (DESIGN.md G5).
##
## Single source of truth for the Godot client's colours. The bundled Theme
## resource copies these values for interface elements and code-drawn art, and
## `tests/test_palette_and_theme.gd` guards against drift between the two.
extends RefCounted

## Deep burgundy table/background.
const OXBLOOD := Color("#3b0d14")
## Walnut wood surfaces and panel fills.
const WALNUT := Color("#4a2c1a")
## Gold accents, focus rings, and display titles.
const GOLD := Color("#c9a227")
## Parchment panels and light text.
const PARCHMENT := Color("#f0e2c4")
## Wax-seal red highlights and primary accents.
const WAX_SEAL := Color("#a11d1d")
## Dark ink text on parchment.
const INK := Color("#2a1a12")
