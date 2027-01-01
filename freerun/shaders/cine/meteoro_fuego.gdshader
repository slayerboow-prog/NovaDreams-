shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// La funda de fuego del meteorito al entrar: un plasma blanco por delante que se deshace en lenguas naranjas y rojas
// hacia la cola.
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap;
uniform float fuerza = 1.0;
uniform float largo = 1.0;                                   // la cola larga pide lenguas más estiradas
varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float u = clamp(lp.z * 0.5 + 0.5, 0.0, 1.0);                             // 0: por delante · 1: la cola
	float ang = atan(lp.x, lp.y) / 6.2832;
	// lenguas largas que corren hacia atrás: dos capas a distinta velocidad, sin costura
	float n = texture(ruido, vec2(ang * 2.0, u * 0.55 * largo - TIME * 1.5)).r * 0.6 + texture(ruido, vec2(ang * 5.0 + 0.3, u * 1.3 * largo - TIME * 2.7)).g * 0.4;
	float lengua = smoothstep(0.25, 0.85, n + (1.0 - u) * 0.55);
	float borde = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
	float a = lengua * pow(1.0 - u, 1.7) * mix(0.55, 1.6 * borde, 0.6);
	vec3 c = mix(vec3(1.0, 0.95, 0.80), vec3(1.0, 0.45, 0.10), smoothstep(0.0, 0.35, u));
	c = mix(c, vec3(0.85, 0.12, 0.03), smoothstep(0.35, 0.95, u));
	ALBEDO = c * a * fuerza * 1.9;
}
