shader_type canvas_item;
render_mode unshaded;

// Bicubic (5-tap Catmull-Rom) + Contrast-Adaptive Sharpening nhẹ cho ảnh nền phòng
// giúp hạn chế mờ/vỡ nét khi phóng to (zoom-in mặc định 1.30x và pinch-to-zoom).
uniform float sharpness : hint_range(0.0, 1.0) = 0.18;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 footprint = fwidth(UV) / px;
	if (max(footprint.x, footprint.y) > 1.0) {
		// Avoid sharpening undersampled furniture edges at low zoom.
		vec2 d = fwidth(UV) * 0.25;
		vec2 e = vec2(d.x, -d.y);
		COLOR = (texture(TEXTURE, UV + d) + texture(TEXTURE, UV - d)
				+ texture(TEXTURE, UV + e) + texture(TEXTURE, UV - e)) * 0.25 * v_modulate;
	} else {
		vec2 tex_size = 1.0 / px;
		vec2 sample_pos = UV * tex_size;
		vec2 tc1 = floor(sample_pos - 0.5) + 0.5;
		vec2 f = sample_pos - tc1;
		vec2 f2 = f * f;
		vec2 f3 = f2 * f;

		vec2 w0 = f2 - 0.5 * (f3 + f);
		vec2 w1 = 1.5 * f3 - 2.5 * f2 + 1.0;
		vec2 w3 = 0.5 * (f3 - f2);
		vec2 w2 = 1.0 - w0 - w1 - w3;

		vec2 w12 = w1 + w2;
		vec2 offset12 = w2 / max(w12, vec2(0.0001));

		vec2 tc0 = (tc1 - 1.0) * px;
		vec2 tc3 = (tc1 + 2.0) * px;
		vec2 tc12 = (tc1 + offset12) * px;

		vec4 c = vec4(0.0);
		c += texture(TEXTURE, vec2(tc12.x, tc0.y)) * (w12.x * w0.y);
		c += texture(TEXTURE, vec2(tc0.x, tc12.y)) * (w0.x * w12.y);
		c += texture(TEXTURE, vec2(tc12.x, tc12.y)) * (w12.x * w12.y);
		c += texture(TEXTURE, vec2(tc3.x, tc12.y)) * (w3.x * w12.y);
		c += texture(TEXTURE, vec2(tc12.x, tc3.y)) * (w12.x * w3.y);
		float weight_sum = w12.x * w0.y + w0.x * w12.y + w12.x * w12.y + w3.x * w12.y + w12.x * w3.y;
		c /= max(weight_sum, 0.0001);

		if (sharpness > 0.001) {
			vec3 n = texture(TEXTURE, UV + vec2(0.0, -px.y)).rgb;
			vec3 s = texture(TEXTURE, UV + vec2(0.0, px.y)).rgb;
			vec3 e = texture(TEXTURE, UV + vec2(px.x, 0.0)).rgb;
			vec3 w = texture(TEXTURE, UV + vec2(-px.x, 0.0)).rgb;

			vec3 mn = min(c.rgb, min(min(n, s), min(e, w)));
			vec3 mx = max(c.rgb, max(max(n, s), max(e, w)));
			vec3 amp = sqrt(clamp(min(mn, 1.0 - mx) / max(mx, vec3(0.001)), 0.0, 1.0));
			vec3 weight = -amp * (sharpness * 0.22);
			vec3 neighbors = (n + s + e + w) * weight;
			c.rgb = clamp((c.rgb + neighbors) / (1.0 + 4.0 * weight), 0.0, 1.0);
		}
		COLOR = c * v_modulate;
	}
}
