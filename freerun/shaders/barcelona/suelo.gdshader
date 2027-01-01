shader_type spatial;
#include "luces.gdshaderinc"
// Suelo de Barcelona recién llovido. 0 = panot de flor, 1 = adoquín, 2 = asfalto, 3 = ondas de La Rambla, 4 = hexágonos de Gaudí. Los reflejos salen de los mapas horneados:
// se sigue el rayo reflejado y se mira qué farola o neón hay a esa altura y si un edificio tapa el cielo.
uniform sampler2D ta : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D na : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 media = vec3(0.2);
uniform vec3 tinte = vec3(0.2);
uniform float escala = 0.5;
uniform int tipo = 0;
uniform sampler2D m_color : source_color, filter_linear, repeat_disable;      // color real del pavimento, de la foto aérea (solo en la costa)
uniform sampler2D m_acera : filter_linear, repeat_disable, hint_default_black;      // 0 = adoquín rosado, 1 = cemento verde (leído en las fotos de las calles)
uniform float con_color = 0.0; uniform float banda = 1.0; uniform float nuevo = 0.0;
uniform float lluvia = 1.0;          // 1 = recién llovido, 0.3 = calle regada
uniform int pasos = 6;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = length(VERTEX); vec2 uv = wp.xz * escala;
	vec3 t = texture(ta, uv).rgb / media; vec3 n = texture(na, uv).xyz;
	if (tipo == 2 && nuevo > 0.0) { vec3 md = textureLod(ta, uv, 9.0).rgb / media; t = mix(t, max(t, md * 0.84), nuevo); n = mix(n, vec3(0.5, 0.5, 1.0), nuevo); }      // asfalto cuidado: casi sin grietas
	if (banda < 0.5) { t = mix(vec3(1.0), t, 0.38); n = mix(vec3(0.5, 0.5, 1.0), n, 0.45); }
	float n1 = texture(ruido, wp.xz * 0.043).r; float n2 = texture(ruido, wp.xz * 0.21).g;
	vec3 c = t * tinte; float hueco = clamp(1.15 - dot(t, vec3(0.34)), 0.0, 1.0);
	float losas = tipo == 0 ? step(0.5, textureLod(m_acera, en_mapa(wp.xz), 0.0).r) : 0.0;
	if (tipo == 0) { c = vec3(0.350, 0.338, 0.314) * mix(1.0, dot(t, vec3(0.34)), 0.30); }      // hormigón gris claro y cálido, medido a ojo en las fotos de fachada del Catastro
	if (tipo == 0 && losas > 0.5) {      // callejones del casco antiguo: losas de piedra de 60 x 40 a rompejuntas
		vec2 g = wp.xz / vec2(0.62, 0.40); g.x += 0.5 * mod(floor(g.y), 2.0) + 0.17 * fract(sin(floor(g.y) * 7.7) * 91.3); vec2 f = abs(fract(g) - 0.5); vec2 px = clamp(fwidth(wp.xz) / vec2(0.62, 0.40), vec2(0.0), vec2(0.5)); vec2 j2 = smoothstep(vec2(0.478, 0.468) - px, vec2(0.492, 0.488), f);
		float ju = max(j2.x, j2.y) * (1.0 - smoothstep(0.2, 0.5, max(px.x, px.y))); float v = fract(sin(dot(floor(g), vec2(12.9898, 78.233))) * 43758.5); c = vec3(0.335, 0.325, 0.305) * mix(1.0, dot(t, vec3(0.34)), 0.40) * (0.90 + 0.17 * v) * (1.0 - 0.42 * ju); hueco = max(hueco * 0.4, ju);
	}
	else if (tipo == 0) {
		vec2 g = wp.xz / 0.21; vec2 f = fract(g) - 0.5; float an = atan(f.y, f.x); float r = length(f); float ce = 1.0 - smoothstep(12.0, 30.0, d);
		float px = clamp(fwidth(g.x) + fwidth(g.y), 0.0, 0.5); float pet = 0.27 + 0.10 * cos(an * 4.0); float li = 1.0 - smoothstep(0.014, 0.032 + px, abs(r - pet)); li = max(li, 1.0 - smoothstep(0.012, 0.028 + px, abs(r - 0.09)));
		li = max(li, (1.0 - smoothstep(0.010, 0.024 + px, min(abs(f.x), abs(f.y)))) * smoothstep(0.09 - px, 0.09 + px, r) * (1.0 - smoothstep(0.30 - px, 0.30 + px, r))); li *= 1.0 - smoothstep(0.12, 0.45, px); float ju = smoothstep(0.466 - px, 0.488, max(abs(f.x), abs(f.y))) * (1.0 - smoothstep(0.2, 0.5, px));
		float v = fract(sin(dot(floor(g), vec2(12.9898, 78.233))) * 43758.5); c *= 0.93 + 0.12 * v; float su = max(li * 0.20, ju * 0.30); c *= 1.0 - su * mix(0.4, 1.0, ce); hueco = max(hueco * 0.5, su);
	}
	bool liso = tipo == 0 || tipo >= 5;
	float cenefa = 1.0; vec3 real = vec3(0.0);
	if (con_color > 0.5 && tipo == 5) { real = textureLod(m_color, en_mapa(wp.xz), 0.0).rgb; float sat = max(real.r, max(real.g, real.b)) - min(real.r, min(real.g, real.b)); cenefa = 1.0 - smoothstep(0.05, 0.10, sat); }
	if (tipo == 7) {                 // aceras de Torrevieja: adoquín rosado de 10 x 20 en espiga o cemento pintado de verde
		vec2 p = wp.xz / 0.105; vec2 ip = floor(p); vec2 f = p - ip; float m = mod(ip.x - ip.y, 4.0); vec2 id = ip; float j = 0.05; float px = clamp(max(fwidth(p.x), fwidth(p.y)), 0.0, 1.0);
		vec4 bo = vec4(f.x, 1.0 - f.x, f.y, 1.0 - f.y);
		if (m < 0.5) { bo.y = 1.0; } else if (m < 1.5) { bo.x = 1.0; id.x -= 1.0; } else if (m < 2.5) { bo.z = 1.0; } else { bo.w = 1.0; id.y += 1.0; }
		float ju = (1.0 - smoothstep(j, j + 0.05 + px, min(min(bo.x, bo.y), min(bo.z, bo.w)))) * (1.0 - smoothstep(0.25, 0.8, px)); float r = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5);
		float lt = dot(t, vec3(0.34)); vec3 rosa = vec3(0.300, 0.222, 0.200) * (0.88 + 0.24 * r * (1.0 - px)) * mix(1.0, lt, 0.30) * (1.0 - 0.42 * ju);
		float ve = smoothstep(0.35, 0.65, textureLod(m_acera, en_mapa(wp.xz), 0.0).r); float gas = smoothstep(0.50, 0.72, n1 * 0.55 + n2 * 0.45); vec2 pa = abs(fract(wp.xz / 2.4) - 0.5); float co = smoothstep(0.494, 0.498, max(pa.x, pa.y)) * (1.0 - smoothstep(20.0, 40.0, d));
		vec3 verde = mix(vec3(0.105, 0.205, 0.120), vec3(0.235, 0.245, 0.215), gas * 0.75) * mix(1.0, lt, 0.25) * (1.0 - 0.4 * co);
		c = mix(rosa, verde, ve); hueco = ju * (1.0 - ve) * 0.5;
	}
	else if (tipo >= 5) {                 // 5 = costa: losa gris clara de 60 x 40 y cenefa más oscura cada 7 m, como se ve en la foto aérea del paseo; 6 = pueblo: baldosa gris de 20 cm con nueve pastillas
		vec2 lo = tipo == 5 ? vec2(1.20, 0.60) : vec2(0.20); vec2 g = wp.xz / lo; g.x += tipo == 5 ? 0.5 * mod(floor(g.y), 2.0) : 0.0; vec2 f = abs(fract(g) - 0.5); vec2 px5 = clamp(fwidth(g), vec2(0.0), vec2(0.5));
		vec2 ju2 = smoothstep(vec2(0.485) - px5, vec2(0.495), f); float ju = max(ju2.x, ju2.y) * (1.0 - smoothstep(0.15, 0.5, max(px5.x, px5.y)));
		if (tipo == 6) { vec2 f9 = abs(fract(g * 3.0) - 0.5); vec2 p9 = clamp(fwidth(g) * 3.0, vec2(0.0), vec2(0.5)); vec2 j9 = smoothstep(vec2(0.40) - p9, vec2(0.47), f9); ju = max(ju, 0.55 * max(j9.x, j9.y) * (1.0 - smoothstep(0.12, 0.4, max(p9.x, p9.y)))); }
		c *= (0.93 + 0.14 * fract(sin(dot(floor(g), vec2(12.9898, 78.233))) * 43758.5)) * (1.0 - (tipo == 5 ? 0.17 : 0.32) * ju); hueco = max(hueco * 0.3, tipo == 5 ? ju * 0.35 : ju);
		if (tipo == 5) { float gb = abs(fract((wp.x * 0.94 + wp.z * 0.34) / 17.0) - 0.5); float pb = clamp(fwidth(wp.x / 17.0) + fwidth(wp.z / 17.0), 0.0, 0.5); c *= mix(1.0, 0.42, banda * cenefa * smoothstep(0.488 - pb, 0.490 + pb, gb) * (1.0 - smoothstep(0.12, 0.5, pb))); }
	}
	if (con_color > 0.5 && tipo == 5) { float gs = dot(real, vec3(0.3, 0.6, 0.1)); c = c / tinte * max(mix(vec3(gs), real, 1.7), vec3(0.0)) * vec3(1.05, 1.0, 0.90) * 0.205; }      // la foto aérea llega lavada por la bruma
	if (tipo == 0 && losas < 0.5) {                 // aceras anchas: encintado de granito cada 4,2 m y paños con distinto tono, para que de lejos se lea el dibujo
		vec2 gb = wp.xz / 4.2; vec2 fb = abs(fract(gb) - 0.5); float pb = clamp(fwidth(gb.x) + fwidth(gb.y), 0.0, 0.5); float ci = smoothstep(0.455 - pb, 0.462 + pb, max(fb.x, fb.y)) * (1.0 - smoothstep(0.10, 0.5, pb));
		vec2 ib = floor(gb); float tb = fract(sin(dot(ib, vec2(27.17, 61.7))) * 5813.3); c *= mix(0.94 + 0.09 * tb, 0.90, ci);
	}
	if (tipo == 3) {                 // pavimento de ondas de La Rambla
		float on = fract((wp.x + wp.z) * 0.78 + 0.16 * sin((wp.x - wp.z) * 3.1)); float px3 = clamp(fwidth((wp.x + wp.z) * 0.78), 0.0, 0.5); float ba = smoothstep(0.5 - px3 - 0.02, 0.5 + px3 + 0.02, abs(on - 0.5) * 2.0);
		c *= mix(vec3(0.72, 0.70, 0.67), vec3(1.16, 1.10, 0.98), mix(ba, 0.5, smoothstep(0.15, 0.5, px3)));
	}
	if (tipo == 4) {                 // panot de Gaudí de Passeig de Gràcia: hexágonos azulados de 25 cm con relieve marino
		vec2 h = wp.xz / 0.43; vec2 s2 = vec2(1.0, 1.7320508); vec2 ha = mod(h, s2) - s2 * 0.5, hb = mod(h - s2 * 0.5, s2) - s2 * 0.5; vec2 gv = dot(ha, ha) < dot(hb, hb) ? ha : hb; vec2 id = h - gv;
		float pxg = clamp(fwidth(h.x) + fwidth(h.y), 0.0, 0.5); vec2 ag = abs(gv); float bo = 0.5 - max(dot(ag, vec2(0.5, 0.8660254)), ag.x); float ju = 1.0 - smoothstep(0.010, 0.026 + pxg, bo);
		float rr = length(gv), an = atan(gv.y, gv.x) + floor(fract(sin(dot(id, vec2(12.98, 78.23))) * 437.5) * 6.0) * 1.0471976;
		float re4 = smoothstep(0.02, 0.10 + pxg, abs(fract(rr * 5.0 - an * 0.4774648) - 0.5)) * (1.0 - smoothstep(0.36, 0.42, rr)); float ce = 1.0 - smoothstep(9.0, 26.0, d);
		c = vec3(0.275, 0.283, 0.278) * mix(1.0, dot(t, vec3(0.34)), 0.25); c *= (1.0 - 0.26 * ju) * mix(0.96, 0.86 + 0.18 * re4, ce) * (0.92 + 0.16 * fract(sin(dot(id, vec2(41.3, 17.1))) * 913.7)); hueco = max(hueco * 0.4, ju);
	}
	c *= liso ? 0.86 + 0.26 * n1 : 0.70 + 0.55 * n1;
	// calle usada: tapas de registro de fundición, parches de obra, chicles y manchas, y mugre acumulada al pie de las paredes
	float met = 0.0;
	{
		vec2 gt = wp.xz / 13.0; vec2 it = floor(gt); float ht = fract(sin(dot(it, vec2(41.3, 17.9))) * 9173.3); vec2 ct = (it + 0.25 + 0.5 * vec2(ht, fract(ht * 7.3))) * 13.0; vec2 dt = wp.xz - ct; float rt = length(dt); float ce2 = 1.0 - smoothstep(30.0, 70.0, d);
		if (ht > 0.62 && rt < 0.42) {
			// tapa de fundición gris: aro, dibujo de tacos en relieve y junta con el asfalto
			float an2 = atan(dt.y, dt.x); float pt = clamp(fwidth(rt) * 9.0, 0.0, 1.0); float taco = smoothstep(0.35, 0.50, abs(fract(rt * 9.0) - 0.5)) * step(0.3, fract(an2 * 2.546)) * step(rt, 0.30); float aro = smoothstep(0.325, 0.335, rt) * (1.0 - smoothstep(0.37, 0.38, rt));
			float junta = smoothstep(0.380, 0.390, rt) * (1.0 - smoothstep(0.410, 0.420, rt)); c = mix(c, vec3(0.300, 0.292, 0.280) * (0.82 + 0.40 * mix(taco, 0.3, pt) + 0.35 * aro) * (0.85 + 0.3 * n2), ce2); c *= 1.0 - 0.55 * junta * ce2; met = 0.12 * ce2; hueco = 0.0;
		}
		vec2 gp = wp.xz / vec2(7.0, 5.0) + 3.7; vec2 ip = floor(gp); float hp = fract(sin(dot(ip, vec2(7.1, 63.7))) * 3571.1); vec2 fp2 = fract(gp) - 0.5;
		if (!liso && hp > 0.80) { float pa = (1.0 - smoothstep(0.22, 0.24, abs(fp2.x))) * (1.0 - smoothstep(0.30, 0.32, abs(fp2.y))); c = mix(c, c * vec3(0.62, 0.62, 0.64), pa * 0.8); }      // parche de zanja
		float ch = texture(ruido, wp.xz * 1.1).b; float chi = smoothstep(0.86, 0.96, ch) * (1.0 - smoothstep(6.0, 14.0, d)); c = mix(c, c * 0.62, chi * 0.5);                      // chicles y gotas
		float ma2 = smoothstep(0.62, 0.86, texture(ruido, wp.xz * 0.027 + 0.61).g); c *= 1.0 - (liso ? 0.12 : 0.28) * ma2;                                                                             // manchas grandes
	}
	float agua = smoothstep(0.50, 0.60, n1 * 0.62 + n2 * 0.30 + hueco * 0.16) * (liso ? 0.75 : 1.0);
	agua *= smoothstep(1.0 - lluvia, 1.35 - lluvia, n1 * 0.6 + n2 * 0.6); float moja = clamp(0.45 * lluvia + 0.55 * agua, 0.0, 1.0); c *= mix(1.0, 0.50, moja);
	vec2 nn = (n.xy * 2.0 - 1.0) * mix(0.75, 0.05, agua) * (1.0 - smoothstep(18.0, 60.0, d) * 0.7);
	vec3 N = normalize(vec3(nn.x, 1.0, -nn.y)); vec3 V = normalize(wp - CAMERA_POSITION_WORLD); vec3 R = reflect(V, N); R.y = max(R.y, 0.035); R = normalize(R);
	vec3 re = vec3(0.0); float tapa = 0.0; float lod = mix(3.2, 0.8, agua);
	if (sol_fijo < 0.5 || agua > 0.02) { for (int i = 0; i < pasos; i++) {
		float h = 1.2 + float(i) * (4.6 / float(pasos)); vec2 q = en_mapa(wp.xz + R.xz * (h / R.y));
		if (q.x > 0.0 && q.y > 0.0 && q.x < 1.0 && q.y < 1.0) { re += textureLod(m_focos, q, lod).rgb * 2.2; }
	} }      // sin charco no hay reflejo que buscar
	re *= 6.0 / float(pasos) * encendido;
	if (sol_fijo < 0.5 || agua > 0.02) { for (int i = 1; i <= (movil > 0.5 ? 2 : 5); i++) {
		float k = float(i * i) * (movil > 0.5 ? 6.0 : 2.0); vec3 p = wp + R * k; vec4 a = textureLod(m_alto, en_mapa(p.xz), 0.0);
		tapa = max(tapa, smoothstep(-1.0, 1.5, a.g * 100.0 - 10.0 - p.y));
	} }
	float fr = 0.04 + 0.96 * pow(1.0 - clamp(dot(-V, N), 0.0, 1.0), 5.0);
	vec2 qm = en_mapa(wp.xz); vec4 am = textureLod(m_alto, qm, 0.0); float hm = wp.y - (am.r * cota.y + cota.x); bool enm = qm.x > 0.004 && qm.y > 0.004 && qm.x < 0.996 && qm.y < 0.996;
	vec3 li = enm ? farolas_q(qm, hm, vec3(0.0, 1.0, 0.0)) : vec3(0.0); float ri = am.b;
	float ao = mix(0.45, 1.0, smoothstep(0.35, 0.95, ri)); c = mix(c * vec3(0.50, 0.50, 0.44), c, smoothstep(0.30, 0.80, ri + (n2 - 0.5) * 0.25));      // mugre y verdín junto a las paredes
	ALBEDO = c * mix(1.0, ao, 0.5); AO = clamp(ao * cielo_suelo(wp), 0.0, 1.0); AO_LIGHT_AFFECT = 0.2; ROUGHNESS = mix(clamp(n.z * 0.75, 0.35, 0.9), 0.07 + 0.16 * smoothstep(3.0, 30.0, d), agua); SPECULAR = mix(0.5, 0.06, tapa) * moja; v_f0 = 0.16 * SPECULAR * SPECULAR;
	if (sol_fijo > 0.5) { vec2 so = enm ? sol_q(qm, max(hm, 0.0)) : vec2(1.0); v_sol = so.x; AO *= mix(0.55, 1.0, so.y); } else { v_sol = 1.0; }
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	AO = max(AO, tipo >= 4 || tipo == 0 ? 0.85 : 0.52);      // acera a la sombra, no negra
	EMISSION = c * li * 1.25 + re * (fr * 1.7 + 0.05) * moja + vec3(0.045, 0.040, 0.050) * tapa * fr * moja + li * fr * 0.25 * tapa * moja;
}
