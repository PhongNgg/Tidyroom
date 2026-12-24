shader_type canvas_item;
// Shader đa dụng cho RoomItem:
// 1. Giảm sáng & giảm bão hòa theo độ sâu bị đè (dim_factor, desaturate) để tách bạch tầng trên / dưới.
// 2. Vẽ viền sáng (outline) quanh silhouette khi Auto-Hint hoặc Blocker Flash lúc bấm nhầm vật bị đè.

uniform vec4 highlight_color : source_color = vec4(1.0, 0.92, 0.35, 1.0);
uniform float highlight_strength : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_speed : hint_range(0.0, 12.0) = 6.0;
uniform float outline_px : hint_range(0.0, 8.0) = 3.5;
uniform float dim_factor : hint_range(0.3, 1.0) = 1.0;
uniform float desaturate : hint_range(0.0, 1.0) = 0.0;
uniform vec3 dim_tint : source_color = vec3(0.92, 0.94, 1.0);

varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

void fragment() {
	#include "res://shaders/sprite_filter.gdshaderinc"
	vec3 rgb = tex.rgb;

	// Làm tối & giảm bão hòa nhẹ theo chiều sâu che khuất (chỉ chạy khi vật bị đè)
	if (desaturate > 0.001 || dim_factor < 0.999) {
		float luma = dot(rgb, vec3(0.299, 0.587, 0.114));
		rgb = mix(rgb, vec3(luma), desaturate);
		vec3 tint = mix(vec3(1.0), dim_tint, clamp((1.0 - dim_factor) * 2.5, 0.0, 1.0));
		rgb *= dim_factor * tint;
	}

	float out_a = tex.a;
	if (highlight_strength > 0.01) {
		float pulse = 0.65 + 0.35 * sin(TIME * pulse_speed);
		float str = highlight_strength * pulse;
		// Pha sáng nhẹ thân vật phẩm
		rgb = mix(rgb, highlight_color.rgb, str * 0.38);

		// Viền sáng thật quanh rìa alpha (8 hướng, chỉ lấy mẫu khi đang highlight -> 0 chi phí lúc bình thường)
		if (tex.a < 0.85 && outline_px > 0.1) {
			vec2 step_uv = TEXTURE_PIXEL_SIZE * outline_px;
			float n_alpha = 0.0;
			n_alpha = max(n_alpha, texture(TEXTURE, UV + vec2( step_uv.x, 0.0)).a);
			n_alpha = max(n_alpha, texture(TEXTURE, UV + vec2(-step_uv.x, 0.0)).a);
			n_alpha = max(n_alpha, texture(TEXTURE, UV + vec2(0.0,  step_uv.y)).a);
			n_alpha = max(n_alpha, texture(TEXTURE, UV + vec2(0.0, -step_uv.y)).a);
			n_alpha = max(n_alpha, texture(TEXTURE, UV + vec2( step_uv.x,  step_uv.y) * 0.707).a);
			n_alpha = max(n_alpha, texture(TEXTURE, UV + vec2(-step_uv.x,  step_uv.y) * 0.707).a);
			n_alpha = max(n_alpha, texture(TEXTURE, UV + vec2( step_uv.x, -step_uv.y) * 0.707).a);
			n_alpha = max(n_alpha, texture(TEXTURE, UV + vec2(-step_uv.x, -step_uv.y) * 0.707).a);
			float rim = clamp(n_alpha - tex.a, 0.0, 1.0) * str;
			if (rim > 0.02) {
				rgb = mix(rgb, highlight_color.rgb, clamp(rim * 1.4, 0.0, 1.0));
				out_a = max(out_a, rim);
			}
		}
	}

	COLOR = vec4(rgb, out_a) * vertex_tint;
}
