shader_type canvas_item;
render_mode unshaded;

// Lightweight 5-tap Contrast-Adaptive Sharpening cho ảnh nền phòng trên mobile:
// - Zoom out (footprint > 1.05): dùng thẳng 1 tap hardware mipmap (không lấy mẫu lặp).
// - Zoom in: 1 tap trung tâm + 4 tap lân cận CAS nhẹ giúp giữ nét rõ mà giảm gần 50% băng thông GPU.
uniform float sharpness : hint_range(0.0, 1.0) = 0.22;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 footprint = fwidth(UV) / px;
	if (sharpness > 0.001 && max(footprint.x, footprint.y) <= 1.05) {
		vec3 n = texture(TEXTURE, UV + vec2(0.0, -px.y)).rgb;
		vec3 s = texture(TEXTURE, UV + vec2(0.0, px.y)).rgb;
		vec3 e = texture(TEXTURE, UV + vec2(px.x, 0.0)).rgb;
		vec3 w = texture(TEXTURE, UV + vec2(-px.x, 0.0)).rgb;

		vec3 mn = min(c.rgb, min(min(n, s), min(e, w)));
		vec3 mx = max(c.rgb, max(max(n, s), max(e, w)));
		vec3 amp = clamp(min(mn, 1.0 - mx) / max(mx, vec3(0.001)), 0.0, 1.0);
		vec3 weight = -amp * (sharpness * 0.28);
		vec3 neighbors = (n + s + e + w) * weight;
		c.rgb = clamp((c.rgb + neighbors) / (1.0 + 4.0 * weight), 0.0, 1.0);
	}
	COLOR = c * v_modulate;
}
