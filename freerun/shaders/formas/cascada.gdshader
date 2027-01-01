shader_type spatial;
// Cascada lejana de las ruinas flotantes
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 tinte : source_color = vec3(0.75, 0.62, 0.85);
void fragment() {
	float n = texture(ruido, vec2(UV.x * 0.9, UV.y * 0.22 - TIME * 0.16)).r * 0.6 + texture(ruido, vec2(UV.x * 2.6, UV.y * 0.4 - TIME * 0.3)).r * 0.4;
	float b = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x) * smoothstep(1.0, 0.55, UV.y);
	ALBEDO = tinte * smoothstep(0.34, 0.70, n) * b * 0.75;
	ALPHA = 1.0;
}
