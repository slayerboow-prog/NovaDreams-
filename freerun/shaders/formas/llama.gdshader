shader_type spatial;
// Llamas que salen de la silueta en el modo dominado: una copia del cuerpo, hinchada y deshilachada hacia arriba
render_mode unshaded, fog_disabled, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform float fuerza = 0.0;
uniform float oscura = 0.0;
uniform float manos = 0.0;                 // súper nova: el fuego se concentra en las palmas
uniform float grosor = 0.04;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 w;
varying float pies;
varying float mano_v;
uniform float suelo_y = -99.0;
void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 nw = normalize(mat3(MODEL_MATRIX) * NORMAL);
	float n = textureLod(ruido, vec2(p.x + p.z, p.y * 0.8) * 1.6 + vec2(0.0, -TIME * 0.8), 2.0).r;
	p += nw * grosor * (0.35 + 1.5 * n) * mix(1.0, 1.5, smoothstep(0.55, 0.05, p.y - suelo_y)) * mix(1.0, 1.9, manos * COLOR.b) + vec3(0.0, 1.0, 0.0) * grosor * 1.5 * smoothstep(0.35, 0.8, n) * (0.4 + max(nw.y, 0.0));
	pies = smoothstep(0.55, 0.05, p.y - suelo_y);
	mano_v = COLOR.b;
	w = p;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	float ca = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float a = texture(ruido, vec2(w.x + w.z, w.y * 0.55) * 2.1 + vec2(0.0, -TIME * 0.95)).r;
	float b = texture(ruido, vec2(w.x - w.z, w.y * 0.6) * 4.7 + vec2(0.3, -TIME * 1.5)).r;
	float f = smoothstep(0.50, 0.78, a * 0.62 + b * 0.38);
	float suave = smoothstep(0.0, 0.42, ca) * (1.0 - 0.96 * smoothstep(0.45, 0.95, ca));
	vec3 c = mix(mix(vec3(0.80, 0.27, 0.022), vec3(1.0, 0.58, 0.17), f), mix(vec3(0.36, 0.04, 0.95), vec3(0.80, 0.42, 1.0), f), oscura);
	ALBEDO = c * f * suave * fuerza * mix(0.95, 1.05, oscura) * mix(1.0, 0.55, pies) * mix(1.0, 3.2, manos * mano_v);
	ALPHA = 1.0;
}
