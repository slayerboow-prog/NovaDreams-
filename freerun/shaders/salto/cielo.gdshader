shader_type sky;
// Cielo de otro mundo: degradado, dos soles, un planeta con anillo, estrellas, nubes altas y aurora. Todo se enciende con sus parámetros.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 alto = vec3(0.05, 0.12, 0.30);
uniform vec3 medio = vec3(0.45, 0.40, 0.55);
uniform vec3 bajo = vec3(1.2, 0.75, 0.45);
uniform vec3 suelo = vec3(0.10, 0.09, 0.12);
uniform vec3 sol_a = vec3(0.0, 0.2, -1.0);
uniform vec3 sol_a_c = vec3(1.0, 0.7, 0.4);
uniform float sol_a_t = 0.05;
uniform vec3 sol_b = vec3(0.4, 0.5, -1.0);
uniform vec3 sol_b_c = vec3(0.7, 0.85, 1.0);
uniform float sol_b_t = 0.0;
uniform vec3 astro = vec3(-0.5, 0.45, -1.0);
uniform float astro_t = 0.0;
uniform vec3 astro_c = vec3(0.75, 0.70, 0.85);
uniform float estrellas = 0.0;
uniform float fugaz = -1.0;              // 0..1: por dónde va la estrella fugaz (fuera de ese margen, no hay)
uniform vec3 fugaz_de = vec3(-0.5, 0.75, -0.6);
uniform vec3 fugaz_a = vec3(0.35, 0.45, -0.9);
uniform float nubes = 0.5;
uniform vec3 nube_c = vec3(1.0, 0.8, 0.65);
uniform float aurora = 0.0;
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec3 sol(vec3 d, vec3 s, vec3 c, float t) {
	float m = max(dot(d, normalize(s)), 0.0);
	float a = acos(clamp(m, 0.0, 1.0));
	return c * (smoothstep(t, t * 0.86, a) * 6.0 + exp(-a / (t * 2.2)) * 1.3 + pow(m, 6.0) * 0.30);
}
void sky() {
	vec3 d = EYEDIR; float y = d.y;
	vec3 c = mix(bajo, medio, smoothstep(0.0, 0.26, y));
	c = mix(c, alto, smoothstep(0.16, 0.80, y));
	if (estrellas > 0.0 && y > 0.0) {
		vec3 q = d * 190.0; vec3 i = floor(q);
		float s = h(i.xy + i.z * 17.0);
		// cada estrella parpadea a su ritmo; unas pocas, las más vivas, casi se apagan y vuelven
		float guino = 0.62 + 0.38 * sin(TIME * (1.6 + 5.0 * fract(s * 91.7)) + s * 640.0);
		guino *= 0.8 + 0.2 * sin(TIME * 9.0 * fract(s * 37.3) + s * 211.0);
		c += vec3(0.8, 0.9, 1.0) * step(0.9965, s) * smoothstep(0.5, 0.1, length(fract(q) - 0.5)) * estrellas * smoothstep(0.05, 0.5, y) * (0.5 + s) * guino * 1.25;
		float v = texture(ruido, d.xz * 0.35 + d.y * 0.2).r;                                   // un brazo de galaxia
		c += vec3(0.35, 0.22, 0.60) * smoothstep(0.45, 0.85, v) * smoothstep(0.35, 0.0, abs(d.x * 0.6 + d.y - 0.75)) * estrellas * 0.55;
	}
	if (fugaz > 0.0 && fugaz < 1.0) {                                                      // una estrella fugaz: la cabeza y su cola, que se apaga
		vec3 fb = normalize(mix(fugaz_de, fugaz_a, fugaz));
		vec3 fa = normalize(mix(fugaz_de, fugaz_a, max(fugaz - 0.24, 0.0)));
		vec3 ab = fb - fa;
		float ft = clamp(dot(d - fa, ab) / max(dot(ab, ab), 0.00001), 0.0, 1.0);
		float fd = length(d - (fa + ab * ft));
		float cola = smoothstep(0.0035, 0.0, fd) * ft * ft + smoothstep(0.014, 0.0, fd) * 0.22 * ft;
		float cabeza = smoothstep(0.011, 0.0, length(d - fb));
		c += vec3(1.0, 0.95, 0.84) * (cola * 1.7 + cabeza * 2.6) * sin(fugaz * 3.14159);
	}
	if (astro_t > 0.0) {                                                                   // planeta con anillo, iluminado por el primer sol
		vec3 pz = normalize(astro); vec3 px = normalize(cross(vec3(0.0, 1.0, 0.0), pz)); vec3 py = cross(pz, px);
		if (dot(d, pz) > 0.0) {
			vec2 p = vec2(dot(d, px), dot(d, py)) / dot(d, pz) / astro_t;
			float r = length(p);
			vec2 an = vec2(p.x * 0.94 + p.y * 0.34, (p.y * 0.94 - p.x * 0.34) / 0.26);
			float ra = length(an);
			float banda = smoothstep(1.35, 1.42, ra) * smoothstep(2.25, 2.15, ra) * (0.55 + 0.45 * sin(ra * 38.0)) * (0.6 + 0.4 * sin(ra * 9.0));
			float detras = step(0.0, an.y) * step(r, 1.0);
			vec3 velo = mix(c, c + astro_c * 0.5, 0.55);
			if (r < 1.0) {
				vec3 n = vec3(p, sqrt(1.0 - r * r));
				vec3 L = normalize(vec3(dot(normalize(sol_a), px), dot(normalize(sol_a), py), -0.25));
				float luz = smoothstep(-0.15, 0.6, dot(n, L));
				float fr = n.y * 7.0 + texture(ruido, vec2(n.x * 0.2, n.y * 0.9)).r * 2.2;
				vec3 pc = astro_c * (0.75 + 0.25 * sin(fr)) * (0.10 + 0.9 * luz);
				c = mix(c, mix(c * 0.65, pc + c * 0.35, 0.92), smoothstep(1.0, 0.985, r));
			}
			c = mix(c, velo, banda * (1.0 - detras) * 0.85);
		}
	}
	c += sol(d, sol_a, sol_a_c, sol_a_t);
	if (sol_b_t > 0.0) c += sol(d, sol_b, sol_b_c, sol_b_t);
	// los discos de los soles no los tapa ninguna nube: tienen que verse enteros
	float disco = smoothstep(sol_a_t * 1.25, sol_a_t * 0.9, acos(clamp(dot(d, normalize(sol_a)), -1.0, 1.0)));
	if (sol_b_t > 0.0) disco = max(disco, smoothstep(sol_b_t * 1.25, sol_b_t * 0.9, acos(clamp(dot(d, normalize(sol_b)), -1.0, 1.0))));
	if (nubes > 0.0 && y > 0.005) {
		vec2 q = d.xz / (y + 0.12) * 0.11 + TIME * 0.0005;
		float n = texture(ruido, q).r * 0.6 + texture(ruido, q * 2.9 + 0.3).g * 0.4;
		float k = smoothstep(0.50 - nubes * 0.12, 0.80, n) * smoothstep(0.01, 0.16, y) * nubes * (1.0 - disco);
		float s = max(dot(d, normalize(sol_a)), 0.0);
		c = mix(c, mix(medio * 0.55, nube_c * (0.55 + 1.1 * pow(s, 4.0)), 0.35 + 0.65 * (1.0 - smoothstep(0.0, 0.45, y))), k);
	}
	if (aurora > 0.0 && y > 0.02) {
		vec2 q = d.xz / (y + 0.25);
		float w = texture(ruido, vec2(q.x * 0.10 + TIME * 0.004, 0.3)).r;
		float f = texture(ruido, vec2(q.x * 0.9, q.y * 0.05 + TIME * 0.01)).g;
		float cor = smoothstep(0.10, 0.0, abs(q.y * 0.22 + w * 0.9 - 0.75)) + 0.6 * smoothstep(0.08, 0.0, abs(q.y * 0.22 - w * 0.7 + 0.1));
		c += mix(vec3(0.10, 1.0, 0.55), vec3(0.45, 0.25, 1.0), smoothstep(0.1, 0.7, y)) * cor * (0.35 + f * 1.1) * aurora * smoothstep(0.02, 0.2, y);
	}
	c = mix(suelo, c, smoothstep(-0.10, 0.015, y));
	COLOR = c;
}
