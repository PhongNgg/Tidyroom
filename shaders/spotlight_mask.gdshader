shader_type canvas_item;
// Mặt nạ đục lỗ tròn mượt (Spotlight) dùng cho Tutorial FTUE (Lv 1 - Lv 4).

uniform vec2 hole_center = vec2(0.5, 0.5);
uniform float hole_radius : hint_range(0.0, 1.0) = 0.14;
uniform float edge_softness : hint_range(0.005, 0.15) = 0.035;
uniform vec2 viewport_aspect = vec2(1.0, 1.7777);
uniform vec4 overlay_color : source_color = vec4(0.05, 0.06, 0.12, 0.62);

void fragment() {
	vec2 diff = (UV - hole_center) * viewport_aspect;
	float d = length(diff);
	float alpha_mask = smoothstep(hole_radius, hole_radius + edge_softness, d);
	COLOR = vec4(overlay_color.rgb, overlay_color.a * alpha_mask);
}
