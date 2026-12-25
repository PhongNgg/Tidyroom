shader_type canvas_item;

uniform float shine = -0.2;
varying vec2 local_pos;

void vertex() {
	// Keep the outline, shadow and face on the same shallow arc.
	local_pos = VERTEX / vec2(1000.0, 260.0);
	float dx = local_pos.x - 0.5;
	VERTEX.y += 205.0 * dx * dx;
}

void fragment() {
	float y = smoothstep(0.25, 0.78, local_pos.y);
	vec3 gold = mix(vec3(1.0, 1.0, 0.85), vec3(1.0, 0.66, 0.03), y);
	float band = abs(local_pos.x + 0.12 * (local_pos.y - 0.5) - shine);
	gold = mix(gold, vec3(1.0), 1.0 - smoothstep(0.0, 0.12, band));
	// Tint only the white glyphs, preserving the darker strokes.
	COLOR.rgb *= mix(vec3(1.0), gold, smoothstep(0.5, 0.9, COLOR.g));
}
