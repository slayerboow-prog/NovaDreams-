shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// La funda de fuego del meteorito al entrar: blanca por delante, naranja y roja hacia la cola, con llamas que corren hacia atrás.
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap;
uniform float fuerza = 1.0;
varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float u = clamp(lp.z * 0.5 + 0.5, 0.0, 1.0);                             // 0: por delante · 1: la cola
	float ang = atan(lp.x, lp.y);
	float n = texture(ruido, vec2(ang * 0.32, u * 1.6 - TIME * 2.6)).r;
	float n2 = texture(ruido, vec2(ang * 0.9 + 0.4, u * 4.0 - TIME * 4.5)).g;
	float borde = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.3);
	float a = (0.30 + 0.70 * n) * (0.45 + 0.55 * n2) * (1.0 - u) * (1.0 - u) * mix(1.0, borde * 1.9, 0.65);
	vec3 c = mix(vec3(1.0, 0.93, 0.72), vec3(1.0, 0.34, 0.07), smoothstep(0.0, 0.55, u));
	ALBEDO = c * a * fuerza * 2.4;
}
