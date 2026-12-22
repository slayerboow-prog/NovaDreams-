shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Llama y corriente de aire: lenguas que suben por el tubo (UV.y = 1 en la base).
uniform vec4 hot : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform vec4 cool : source_color = vec4(1.0, 0.25, 0.03, 1.0);
uniform float power = 1.0;
uniform float speed = 2.4;
uniform float tongues = 5.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float y = 1.0 - UV.y;
	float ang = UV.x * tongues;
	float q = n(vec2(mod(ang, tongues), y * 4.0 - TIME * speed * 2.0)) * 0.65 + n(vec2(mod(ang * 2.0, tongues * 2.0), y * 9.0 - TIME * speed * 3.4)) * 0.35;
	float a = smoothstep(y * 0.75, y * 0.75 + 0.35, q + 0.18) * (1.0 - smoothstep(0.75, 1.0, y));
	ALBEDO = mix(hot.rgb, cool.rgb, clamp(y * 1.7 - 0.1 + (0.5 - q) * 0.6, 0.0, 1.0));
	ALPHA = clamp(a * 1.3, 0.0, 1.0) * power * hot.a;
}
