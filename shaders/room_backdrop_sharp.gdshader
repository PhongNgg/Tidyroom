shader_type canvas_item;
render_mode unshaded;

// 4-tap Hardware Bicubic (B-spline + subtle crispness) cho ảnh nền phòng khi phóng to:
// - Khi đang di chuyển/zoom nhanh (sharpness <= 0.001) hoặc zoom out (footprint > 0.92):
//   dùng 1 tap hardware mipmap để giữ tối đa FPS trên mobile.
// - Khi đứng yên ở mức zoom gần: lọc 4-tap bicubic làm mịn răng cưa cạnh chéo khi phóng to 1.75x-3.2x.
uniform float sharpness : hint_range(0.0, 1.0) = 0.22;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 footprint = fwidth(UV) / px;
	vec4 c = texture(TEXTURE, UV);
	if (sharpness > 0.001 && max(footprint.x, footprint.y) <= 0.92) {
		vec2 tex_size = 1.0 / px;
		vec2 coord = UV * tex_size - 0.5;
		vec2 f = fract(coord);
		vec2 i = coord - f;
		vec2 f2 = f * f;
		vec2 f3 = f2 * f;
		vec2 inv_f = 1.0 - f;
		vec2 w0 = (inv_f * inv_f * inv_f) * (1.0 / 6.0);
		vec2 w1 = (3.0 * f3 - 6.0 * f2 + 4.0) * (1.0 / 6.0);
		vec2 w2 = (-3.0 * f3 + 3.0 * f2 + 3.0 * f + 1.0) * (1.0 / 6.0);
		vec2 w3 = f3 * (1.0 / 6.0);
		vec2 s0 = w0 + w1;
		vec2 s1 = w2 + w3;
		vec2 t0 = (i - 0.5 + w1 / s0) * px;
		vec2 t1 = (i + 1.5 + w3 / s1) * px;
		vec4 c00 = texture(TEXTURE, vec2(t0.x, t0.y));
		vec4 c10 = texture(TEXTURE, vec2(t1.x, t0.y));
		vec4 c01 = texture(TEXTURE, vec2(t0.x, t1.y));
		vec4 c11 = texture(TEXTURE, vec2(t1.x, t1.y));
		vec4 smooth_col = mix(mix(c11, c01, s0.x), mix(c10, c00, s0.x), s0.y);
		// Pha nhẹ nét gốc để giữ chi tiết vẽ tay mà vẫn khử răng cưa bậc thang
		c.rgb = clamp(smooth_col.rgb + (c.rgb - smooth_col.rgb) * (sharpness * 1.15), 0.0, 1.0);
		c.a = smooth_col.a;
	}
	COLOR = c * v_modulate;
}
