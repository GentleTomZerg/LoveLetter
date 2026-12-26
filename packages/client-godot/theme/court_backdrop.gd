## Painterly dark-fantasy backdrop for every screen (Slay-the-Spire-style
## warm court glow + vignette) with a subtle damask lattice and grain.
extends ColorRect

const BACKDROP_SHADER := preload("res://theme/court_backdrop.gdshader")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color("#120507")
	var mat := ShaderMaterial.new()
	mat.shader = BACKDROP_SHADER
	material = mat
