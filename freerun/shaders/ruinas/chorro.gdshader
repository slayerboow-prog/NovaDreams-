shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
void fragment() {
	float a = texture(ruido, vec2(UV.x * 0.55, UV.y * 0.18 - TIME * 0.55)).b;
	float b = texture(ruido, vec2(UV.x * 1.3 + 0.4, UV.y * 0.30 - TIME * 0.8)).g;
	float s = smoothstep(0.35, 0.75, a * 0.6 + b * 0.5);
	float e = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	ALBEDO = mix(vec3(0.25, 0.5, 0.52), vec3(0.95), s);
	ROUGHNESS = 0.4;
	ALPHA = clamp((0.35 + 0.6 * s) * e + smoothstep(0.75, 1.0, UV.y) * 0.3 * e, 0.0, 0.95);
}
