shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
// Bruma violeta que se derrama por el suelo
uniform float t0 = -1.0;
uniform float abre = 1.0;
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float v(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y); }
void fragment() {
	float t = t0 >= 0.0 ? t0 : TIME;
	vec2 u = (UV - 0.5) * 2.0;
	float m = v(u * 3.0 + vec2(t * 0.3, 0.0)) * 0.6 + v(u * 7.0 - t * 0.35) * 0.4;
	float a = smoothstep(1.0, 0.0, length(u) + (0.5 - m) * 0.45) * abre;
	ALBEDO = mix(vec3(0.16, 0.05, 0.62), vec3(0.58, 0.42, 1.0), a) * a * 0.75;
}
