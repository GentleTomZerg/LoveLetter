shader_type canvas_item;

uniform float vignette_strength : hint_range(0.0, 1.5) = 0.9;
uniform float pattern_strength : hint_range(0.0, 0.5) = 0.17;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void fragment() {
	vec2 uv = UV;
	vec2 centered = (uv - vec2(0.5, 0.48)) * vec2(1.0, 1.12);
	float dist = length(centered);

	vec3 abyss = vec3(0.024, 0.009, 0.013);
	vec3 wine = vec3(0.165, 0.036, 0.055);
	vec3 warm = vec3(0.300, 0.105, 0.085);
	vec3 col = mix(warm, wine, smoothstep(0.05, 0.62, dist));
	col = mix(col, abyss, smoothstep(0.42, 1.02, dist));

	// Subtle damask diamond lattice, strongest near the warm centre.
	vec2 g = uv * vec2(34.0, 19.0);
	vec2 cell = fract(g) - 0.5;
	float diamond = abs(cell.x) + abs(cell.y);
	float band = smoothstep(0.40, 0.47, diamond) - smoothstep(0.47, 0.54, diamond);
	float fade = 1.0 - smoothstep(0.18, 0.88, dist);
	col += vec3(0.16, 0.10, 0.04) * band * pattern_strength * fade;

	// Warm radial glow behind the table.
	col += vec3(0.16, 0.05, 0.035) * exp(-3.2 * dist);

	// Painterly grain / brush noise.
	float grain = hash21(floor(uv * vec2(1920.0, 1080.0)));
	col += (grain - 0.5) * 0.028;

	// Deep vignette to frame the dashboard.
	col *= 1.0 - vignette_strength * smoothstep(0.52, 1.12, dist);
	COLOR = vec4(col, 1.0);
}
