shader_type canvas_item;
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

void fragment() {
	#include "res://shaders/sprite_filter.gdshaderinc"
	COLOR = tex * vertex_tint;
}
