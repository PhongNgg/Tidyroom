shader_type canvas_item;
render_mode unshaded;

// At 1 the screen is fully covered and the next room can be mounted.
uniform float progress : hint_range(0.0, 2.0) = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) / SCREEN_PIXEL_SIZE;
	float r = length(p) / length(0.5 / SCREEN_PIXEL_SIZE);
	float edge = progress < 1.0 ? progress * 1.16 - 0.08 - r : r - (progress - 1.0) * 1.16 + 0.08;
	vec3 rim = mix(vec3(1.0, 0.56, 0.08), vec3(1.0, 0.84, 0.28), smoothstep(0.01, 0.017, edge));
	vec3 fill = mix(rim, vec3(1.0, 0.96, 0.8), smoothstep(0.045, 0.065, edge));
	COLOR = vec4(fill, smoothstep(0.0, 0.003, edge));
}
