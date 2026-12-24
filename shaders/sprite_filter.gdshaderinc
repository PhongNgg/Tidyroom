// Keep translucent samples from tinting opaque neighbors when shrinking sprites.
vec4 tex;
vec2 dx = dFdx(UV);
vec2 dy = dFdy(UV);
vec2 span = (abs(dx) + abs(dy)) / TEXTURE_PIXEL_SIZE;
if (max(span.x, span.y) <= 1.35) {
	tex = texture(TEXTURE, UV);
} else {
	// Rotated sample grid covers four distinct rows and columns.
	vec2 a = (3.0 * dx + dy) * 0.125;
	vec2 b = (dx - 3.0 * dy) * 0.125;
	vec4 p = texture(TEXTURE, UV + a);
	vec4 q = texture(TEXTURE, UV - a);
	vec4 r = texture(TEXTURE, UV + b);
	vec4 s = texture(TEXTURE, UV - b);
	float alpha = p.a + q.a + r.a + s.a;
	vec3 rgb = p.rgb * p.a + q.rgb * q.a + r.rgb * r.a + s.rgb * s.a;
	tex = vec4(rgb / max(alpha, 0.0001), alpha * 0.25);
}
