shader_type spatial;
#include "luces.gdshaderinc"
// Suelo de Barcelona recién llovido. 0 = panot de flor, 1 = adoquín, 2 = asfalto. Los reflejos salen de los mapas horneados:
// se sigue el rayo reflejado y se mira qué farola o neón hay a esa altura y si un edificio tapa el cielo.
uniform sampler2D ta : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D na : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 media = vec3(0.2);
uniform vec3 tinte = vec3(0.2);
uniform float escala = 0.5;
uniform int tipo = 0;
uniform float lluvia = 1.0;          // 1 = recién llovido, 0.3 = calle regada
uniform int pasos = 6;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = length(VERTEX); vec2 uv = wp.xz * escala;
	vec3 t = texture(ta, uv).rgb / media; vec3 n = texture(na, uv).xyz;
	float n1 = texture(ruido, wp.xz * 0.043).r; float n2 = texture(ruido, wp.xz * 0.21).g;
	vec3 c = t * tinte; float hueco = clamp(1.15 - dot(t, vec3(0.34)), 0.0, 1.0);
	if (tipo == 0) {
		vec2 g = wp.xz / 0.21; vec2 f = fract(g) - 0.5; float an = atan(f.y, f.x); float r = length(f); float ce = 1.0 - smoothstep(12.0, 30.0, d);
		float px = clamp(fwidth(g.x) + fwidth(g.y), 0.0, 0.5); float pet = 0.27 + 0.10 * cos(an * 4.0); float li = 1.0 - smoothstep(0.014, 0.032 + px, abs(r - pet)); li = max(li, 1.0 - smoothstep(0.012, 0.028 + px, abs(r - 0.09)));
		li = max(li, (1.0 - smoothstep(0.010, 0.024 + px, min(abs(f.x), abs(f.y)))) * smoothstep(0.09 - px, 0.09 + px, r) * (1.0 - smoothstep(0.30 - px, 0.30 + px, r))); li *= 1.0 - smoothstep(0.12, 0.45, px); float ju = smoothstep(0.466 - px, 0.488, max(abs(f.x), abs(f.y))) * (1.0 - smoothstep(0.2, 0.5, px));
		float v = fract(sin(dot(floor(g), vec2(12.9898, 78.233))) * 43758.5); c *= 0.84 + 0.30 * v; float su = max(li * 0.30, ju * 0.55); c *= 1.0 - su * mix(0.4, 1.0, ce); hueco = max(hueco * 0.5, su);
	}
	c *= 0.70 + 0.55 * n1;
	float agua = smoothstep(0.50, 0.60, n1 * 0.62 + n2 * 0.30 + hueco * 0.16) * (tipo == 0 ? 0.75 : 1.0);
	agua *= smoothstep(1.0 - lluvia, 1.35 - lluvia, n1 * 0.6 + n2 * 0.6); float moja = clamp(0.45 * lluvia + 0.55 * agua, 0.0, 1.0); c *= mix(1.0, 0.50, moja);
	vec2 nn = (n.xy * 2.0 - 1.0) * mix(0.75, 0.05, agua) * (1.0 - smoothstep(18.0, 60.0, d) * 0.7);
	vec3 N = normalize(vec3(nn.x, 1.0, -nn.y)); vec3 V = normalize(wp - CAMERA_POSITION_WORLD); vec3 R = reflect(V, N); R.y = max(R.y, 0.035); R = normalize(R);
	vec3 re = vec3(0.0); float tapa = 0.0; float lod = mix(3.2, 0.8, agua);
	for (int i = 0; i < pasos; i++) {
		float h = 1.2 + float(i) * (4.6 / float(pasos)); vec2 q = en_mapa(wp.xz + R.xz * (h / R.y));
		if (q.x > 0.0 && q.y > 0.0 && q.x < 1.0 && q.y < 1.0) { re += textureLod(m_focos, q, lod).rgb * 2.2; }
	}
	re *= 6.0 / float(pasos) * encendido;
	for (int i = 1; i <= 5; i++) {
		float k = float(i * i) * 2.0; vec3 p = wp + R * k; vec4 a = textureLod(m_alto, en_mapa(p.xz), 0.0);
		tapa = max(tapa, smoothstep(-1.0, 1.5, a.g * 100.0 - 10.0 - p.y));
	}
	float fr = 0.04 + 0.96 * pow(1.0 - clamp(dot(-V, N), 0.0, 1.0), 5.0);
	vec3 li = farolas(wp, vec3(0.0, 1.0, 0.0)); float ri = textureLod(m_alto, en_mapa(wp.xz), 0.0).b;
	float ao = mix(0.45, 1.0, smoothstep(0.35, 0.95, ri));
	ALBEDO = c * mix(1.0, ao, 0.5); AO = clamp(ao * cielo_suelo(wp), 0.0, 1.0); AO_LIGHT_AFFECT = 0.2; ROUGHNESS = mix(clamp(n.z * 0.75, 0.35, 0.9), 0.07, agua); SPECULAR = mix(0.5, 0.06, tapa) * moja;
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	EMISSION = c * li * 1.25 + re * (fr * 1.7 + 0.05) * moja + vec3(0.045, 0.040, 0.050) * tapa * fr * moja + li * fr * 0.25 * tapa * moja;
}
