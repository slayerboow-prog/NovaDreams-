shader_type spatial;
// Trazos de energía colocados a mano sobre la anatomía. VERTEX = línea central · NORMAL = hacia dónde va · COLOR: azar, grosor (cm), violeta, brillo
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fuerza = 1.0;
uniform float oscura = 0.0;
uniform float nova = 0.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec4 dat;
varying float fino;
void vertex() {
	dat = COLOR;
	float u = UV.x, ta = TIME;
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 tg = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 v = INV_VIEW_MATRIX[3].xyz - p; float d = length(v); v /= d;
	p += vec3(sin(ta * 1.9 + dat.r * 40.0 + u * 7.0), sin(ta * 1.5 + dat.r * 23.0 + u * 5.0), cos(ta * 1.7 + dat.r * 31.0 + u * 6.0)) * 0.0035 * sin(3.14159 * u);
	vec3 l = cross(tg, v); float cl = length(l); l /= max(cl, 0.001);
	float perfil = pow(sin(3.14159 * clamp(u * 0.96 + 0.02, 0.0, 1.0)), 0.55) * (0.55 + 0.75 * textureLod(ruido, vec2(u * 0.35 + dat.r, dat.r * 3.0), 2.0).r);
	float an = dat.g * 0.01 * perfil * mix(2.6, 1.75, nova);
	float px = d * 0.0014;                                     // nunca más fino que un píxel y medio: si no, se deshace en puntos
	fino = clamp(an / max(px, 1e-5), 0.25, 1.0);
	an = max(an, px);
	p += l * (UV.y - 0.5) * 2.0 * an * smoothstep(0.0, 0.3, cl) + v * 0.030;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	float u = UV.x, v = abs(UV.y - 0.5) * 2.0;
	float nucleo = exp(-v * v * 26.0), halo = pow(max(1.0 - v, 0.0), 2.2);
	float corre = pow(0.5 + 0.5 * sin(u * 9.0 - TIME * 3.4 + dat.r * 30.0), 5.0);
	float nudo = exp(-pow((u - 0.18 - 0.6 * dat.r) * 11.0, 2.0));      // cada trazo tiene un punto donde se enciende más
	float vi = nova * dat.b;
	vec3 c1 = mix(mix(vec3(0.84, 0.33, 0.035), vec3(0.42, 0.06, 1.0), oscura), vec3(0.46, 0.08, 1.0), vi), c2 = mix(mix(vec3(1.0, 0.66, 0.27), vec3(0.80, 0.46, 1.0), oscura), vec3(0.88, 0.56, 1.0), vi);
	c2 = mix(c2, mix(vec3(1.0, 0.80, 0.50), vec3(0.93, 0.74, 1.0), dat.b), nova * 0.7);
	nucleo = mix(nucleo, exp(-v * v * 60.0), nova);
	float b = mix(1.0, 0.80, nova) * dat.a * 1.5 * fuerza * fino * smoothstep(0.0, 0.10, u) * smoothstep(1.0, 0.85, u);
	ALBEDO = (c1 * halo * 0.55 + c2 * nucleo * (0.75 + 0.9 * corre + 1.0 * nudo)) * b;
	ALPHA = 1.0;
}
