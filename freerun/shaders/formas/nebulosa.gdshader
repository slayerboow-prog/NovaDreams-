shader_type spatial;
// La cabeza de la materia oscura: nebulosa negra con los bordes violeta. Varias capas de humo a distinta profundidad, que se mueven
// unas respecto a otras al girar: se lee con volumen. El centro es opaco: del personaje no se ve nada. Sube en jirones y se queda atrás al correr.
render_mode unshaded, fog_disabled, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 centro = vec3(0.0);
uniform vec3 camara = vec3(0.0);
uniform vec3 deriva = vec3(0.0);
uniform float fuerza = 0.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
const int CAPAS = 6;
varying vec3 w;
varying vec3 ej_l;
varying vec3 ej_a;
varying vec3 ej_v;
varying float vuelta;
void vertex() {
	ej_v = normalize(camara - centro);
	ej_l = normalize(cross(vec3(0.0, 1.0, 0.0), ej_v) + vec3(1e-5)); ej_a = cross(ej_v, ej_l);
	vuelta = atan(ej_v.x, ej_v.z);
	w = centro + ej_v * 0.20 + (ej_l * (UV.x - 0.5) * 1.05 + ej_a * (0.62 - UV.y) * 1.15);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
float fb(vec2 p) { return texture(ruido, p).r * 0.52 + texture(ruido, p * 2.1 + 0.31).r * 0.28 + texture(ruido, p * 4.3 + 0.73).r * 0.20; }
void fragment() {
	vec3 rd = normalize(w - camara);
	vec3 col = vec3(0.0); float T = 1.0;
	vec2 der = vec2(dot(deriva, ej_l), dot(deriva, ej_a));
	for (int i = 0; i < CAPAS; i++) {                             // de delante a atrás
		float z = mix(0.125, -0.150, float(i) / float(CAPAS - 1));
		float t = dot(centro + ej_v * z - camara, ej_v) / dot(rd, ej_v);
		vec3 h = camara + rd * t - centro;
		vec2 q = vec2(dot(h, ej_l), dot(h, ej_a));
		float sube = max(q.y, 0.0);
		q += der * sube * 1.9;
		float fi = float(i);
		vec2 u = vec2(q.x * 1.15 + (vuelta + fi * 0.41) * 0.22 * (z > 0.0 ? 1.0 : -1.0), q.y * 0.92 - TIME * (0.060 + 0.008 * fi)) + fi * vec2(0.37, 0.19);
		float wr = fb(u * 0.55 + TIME * 0.012), g = fb(u + vec2(wr, -wr) * 0.30);
		// bulto: redondo abajo, en llama hacia arriba; las capas de en medio, más anchas
		float gordo = 0.158 * sqrt(max(1.0 - z * z / 0.034, 0.10));
		float cerca = 1.0 - length(vec2(q.x, q.y > 0.0 ? q.y * 0.52 : q.y * 1.05)) / (gordo * 1.55);
		float d = g + cerca * 0.60 - 0.52;
		float a = smoothstep(-0.010, 0.045, d);
		float filo = exp(-pow((d - 0.004) * 30.0, 2.0)), resp = exp(-max(d, 0.0) * 9.0) * a;
		float limbo = smoothstep(0.035, 0.155, length(q * vec2(1.0, 0.75)));
		float pliegue = exp(-pow(abs(g - 0.53) * 38.0, 2.0)) * a;      // venas de luz dentro del humo
		vec3 e = (vec3(0.50, 0.13, 1.0) * filo * 0.95 + vec3(0.20, 0.025, 0.66) * resp * 0.42) * mix(0.16, 1.0, limbo) + vec3(0.44, 0.10, 0.98) * pliegue * mix(0.07, 0.42, limbo);
		e *= mix(1.0, 0.55, fi / float(CAPAS - 1));
		col += T * e;
		T *= 1.0 - a * 0.93;
	}
	vec2 gp = vec2(dot(w - centro, ej_l), dot(w - centro, ej_a)) * 95.0; vec2 gc = floor(gp), gf = fract(gp) - 0.5; float gh = fract(sin(dot(gc, vec2(12.98, 78.23))) * 43758.5);
	col += vec3(0.80, 0.66, 1.0) * exp(-dot(gf, gf) * 60.0) * step(0.97, gh) * (1.0 - T) * (0.6 + 0.4 * sin(TIME * 3.0 + gh * 300.0));
	float b = smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.90, UV.x) * smoothstep(0.0, 0.14, UV.y) * smoothstep(1.0, 0.90, UV.y);
	ALBEDO = col * fuerza * b; ALPHA = (1.0 - T) * fuerza * b;
}
