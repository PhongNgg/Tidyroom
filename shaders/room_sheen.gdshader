shader_type canvas_item;
// Hiệu ứng vệt ánh nắng quét chéo toàn căn phòng sạch khi hoàn thành màn chơi (ALL CLEAR!).

uniform float progress : hint_range(-0.4, 1.4) = -0.4;
uniform float band_width : hint_range(0.05, 0.4) = 0.16;
uniform vec4 sheen_color : source_color = vec4(1.0, 0.97, 0.82, 0.55);

void fragment() {
	float diag = (UV.x * 0.72 + UV.y * 0.28);
	float dist = abs(diag - progress);
	float band = smoothstep(band_width, 0.0, dist);
	COLOR = vec4(sheen_color.rgb, sheen_color.a * band);
}
