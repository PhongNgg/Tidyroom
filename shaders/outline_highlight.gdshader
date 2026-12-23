shader_type canvas_item;
// Viền sáng phát nháy dùng cho Auto-Hint và Blocker Rim Flash khi bấm vật bị đè.

uniform vec4 highlight_color : source_color = vec4(1.0, 0.92, 0.35, 1.0);
uniform float highlight_strength : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_speed : hint_range(0.0, 12.0) = 6.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float pulse = 0.55 + 0.45 * sin(TIME * pulse_speed);
	float mix_amt = highlight_strength * pulse * 0.55;
	vec3 col = mix(tex.rgb, highlight_color.rgb, mix_amt);
	COLOR = vec4(col, tex.a);
}
