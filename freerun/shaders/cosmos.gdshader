shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Explosión cósmica a pantalla completa: tinta, filamentos, anillos y destello, todo calculado en el momento.
// tipo: 0 vórtice dorado · 1 filamentos · 2 corona de relieve · 3 tinta por capas · 4 nebulosa y estrella · 5 rayos de eyección
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;   // celdas · crestas · nube
uniform int tipo = 0;
uniform float t = 0.0;            // segundos desde que empieza el plano
uniform float R = 0.4;            // radio del frente (1 = media altura)
uniform float zoom = 1.0;
uniform vec2 centro = vec2(0.0);
uniform float aspecto = 1.777;
uniform float destello = 0.0;     // 0..1
uniform float luz = 1.0;
uniform float semilla = 0.0;
uniform vec3 c0 : source_color = vec3(0.02, 0.01, 0.03);   // fondo
uniform vec3 c1 : source_color = vec3(0.6, 0.2, 0.05);
uniform vec3 c2 : source_color = vec3(1.0, 0.6, 0.1);
uniform vec3 c3 : source_color = vec3(1.0, 0.95, 0.8);     // núcleo

vec3 n3(vec2 p) { return texture(ruido, p).rgb; }
// en polares: x da la vuelta exacta (k entero), así no hay costura
vec2 pol(float a, float r, float k, float s) { return vec2(a * k, r * s) + semilla; }
float chispas(vec2 p, float a, float r, float dens) {
	float o = 0.0;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		vec2 q = vec2(a * (90.0 + 50.0 * fi), log(r + 0.05) * (5.0 + fi) - t * (0.7 + 0.25 * fi));
		vec2 c = floor(q); vec2 f = fract(q);
		float h = fract(sin(dot(c, vec2(127.1, 311.7)) + fi * 17.0 + semilla) * 43758.5);
		float w = 0.10 + 0.12 * fract(h * 57.0);
		o += step(1.0 - dens, h) * smoothstep(w, 0.0, abs(f.x - 0.5)) * smoothstep(0.0, 0.25, f.y) * smoothstep(1.0, 0.45, f.y);
	}
	return o;
}
void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspecto, 1.0) * 2.0 / zoom - centro;
	float r = length(p) + 1e-4;
	float a = atan(p.y, p.x) / TAU;
	float grano = fract(sin(dot(floor(UV * 900.0), vec2(12.9898, 78.233)) + t * 3.1) * 43758.5) - 0.5;
	vec3 lento = n3(p * 0.17 + vec2(t * 0.011, -t * 0.008) + semilla);
	vec3 col = c0;
	float nuc = 0.0;      // núcleo de luz
	if (tipo == 0) {                                   // remolino de polvo de oro
		float g = a + 0.055 / (r + 0.12) - t * 0.012;
		vec2 q = vec2(g * 1.0, log(r + 0.10) * 0.40 - t * 0.030) + semilla; q += (n3(q * 2.0 + 0.3).bb - 0.5) * vec2(0.035, 0.022);
		float h = n3(q).b; float h2 = n3(q + vec2(0.004, 0.008)).b;
		float fi = n3(q * vec2(4.0, 5.0) + h * 0.03).b; float po = n3(p * 1.7 + vec2(-t * 0.02, 0.0)).b;
		float an = 0.5 + 0.5 * sin((r + (h - 0.5) * 0.45) * 17.0 - t * 1.7);
		float m = clamp(h * 0.62 + an * 0.24 + (h - h2) * 4.0 + (fi - 0.5) * 0.45 + (po - 0.5) * 0.22 - 0.02, 0.0, 1.4);
		col = mix(c0, c1, smoothstep(0.05, 0.60, m)); col = mix(col, c2, smoothstep(0.50, 1.15, m + (fi - 0.5) * 0.3));
		col += c2 * pow(max(m - 0.55, 0.0), 2.0) * 1.6;
		nuc = 0.020 / (r * r + 0.012) * 0.55;
	} else if (tipo == 1) {                            // celdas que se estiran en filamentos
		float x = r / R; float es = smoothstep(0.25, 1.05, x);
		vec2 w = (lento.rg - 0.5) * 0.12;
		float ce = n3(p * 0.52 / max(R, 0.5) + w * 0.22).r;
		float ra = n3(vec2(a * 9.0 + (n3(vec2(a * 3.0, r * 0.35)).b - 0.5) * 0.05, r * 0.24 - t * 0.05) + semilla).r;
		float ve = 1.0 - smoothstep(0.14, 0.52, mix(ce, ra, es));
		float borde = (n3(vec2(a * 5.0, t * 0.02) + semilla).b - 0.5) * 0.5;
		float den = 1.0 - smoothstep(0.85 + borde, 1.35 + borde * 1.6, x);
		vec3 fo = mix(c2, c3, smoothstep(0.1, 1.2, x) * 0.42) * 1.15;
		col = mix(c0, fo, exp(-max(x - 1.0, 0.0) * 1.1) * (0.75 + 0.35 * lento.b));
		col = mix(col, c1 * mix(0.35, 0.9, es), ve * den * 0.95); col += c3 * (1.0 - ve) * den * smoothstep(0.75, 0.2, abs(x - 0.75)) * 0.25;
		nuc = 0.012 / (r * r + 0.01) * 0.6;
	} else if (tipo == 2) {                            // corona con relieve de tinta
		float w = (n3(vec2(a * 2.0, t * 0.015) + semilla).b - 0.5) * 0.10;
		float d = r - R - w;
		vec2 q = vec2(a * 6.0, d * 1.15 - t * 0.02) + semilla; q += (n3(q * 0.5).bg - 0.5) * 0.14;
		float h = n3(q).g; vec2 gq = vec2(n3(q + vec2(0.006, 0.0)).g - h, n3(q + vec2(0.0, 0.006)).g - h) * 6.0;
		vec2 dir = p / r; vec2 g2 = gq.y * dir + gq.x * vec2(-dir.y, dir.x);
		float li = clamp(0.52 + dot(g2, vec2(0.45, -0.89)) * 1.2, 0.0, 1.6);
		float an = smoothstep(-0.42, 0.02, d) * (1.0 - smoothstep(0.0, 0.05, d));
		float an2 = smoothstep(0.12, 0.17, d) * (1.0 - smoothstep(0.24, 0.42, d));
		vec3 dentro = mix(c2, c0, smoothstep(0.0, 0.85, r / max(R, 0.05)));
		col = mix(dentro, c0 * 0.8 + c1 * 0.05 * exp(-max(d, 0.0) * 2.0), smoothstep(-0.05, 0.05, d));
		vec3 ti = c1 * li * (0.45 + 0.75 * h);
		col = mix(col, ti, an * smoothstep(0.16, 0.42, h + an * 0.35)); col = mix(col, ti * 0.8, an2 * smoothstep(0.3, 0.6, h));
		col += c1 * exp(-abs(d) * 26.0) * 0.55 * (0.4 + h);
		nuc = 0.030 / (r * r + 0.014) * 0.5;
	} else if (tipo == 3) {                            // capas de tinta con dedos en el borde
		float de = n3(vec2(a * 5.0, 0.13 + t * 0.006) + semilla).b; float fi = n3(vec2(a * 14.0, r * 0.25 - t * 0.015) + semilla).g;
		float d = r - R - (de - 0.5) * 0.26 - pow(n3(vec2(a * 11.0, t * 0.008) + semilla).r, 2.0) * 0.07;
		float x = r / R;
		vec3 frio = vec3(0.16, 0.42, 0.95); vec3 b1 = mix(vec3(1.0, 0.62, 0.30), c2, smoothstep(0.10, 0.34, x + (fi - 0.5) * 0.10)); b1 = mix(b1, mix(c2, frio, 0.75), smoothstep(0.36, 0.56, x + (de - 0.5) * 0.45) * (1.0 - smoothstep(0.58, 0.74, x)));
		b1 = mix(b1, c1, smoothstep(0.55, 0.78, x + (fi - 0.5) * 0.22)); b1 = mix(b1, mix(c2, c3, 0.35), smoothstep(0.80, 0.93, x + (fi - 0.5) * 0.12));
		b1 *= 0.62 + 0.62 * fi; b1 += (lento.b - 0.5) * 0.25 * c2;
		col = mix(b1, c0, smoothstep(-0.015, 0.012, d));
		col += mix(c1, c2, de) * exp(-abs(d) * 95.0) * 1.3;
		float d3 = d - 0.34 - (de - 0.5) * 0.2; col += c1 * exp(-abs(d3) * 150.0) * 0.8 * smoothstep(0.25, 0.7, fi);
		col += c1 * exp(-max(d, 0.0) * 4.5) * 0.12;
		nuc = 0.012 / (r * r + 0.012) * 0.40;
	} else if (tipo == 4) {                            // disco de luz fría dentro de una nebulosa
		float g = a + 0.03 / (r + 0.2) + t * 0.006;
		vec2 q = vec2(g * 1.0, r * 0.26 - t * 0.012) + semilla; q += (n3(q * 2.0 + 0.2).bb - 0.5) * 0.03;
		float h = n3(q).b; float s = n3(q * vec2(5.0, 6.0) + h * 0.02).b;
		float d = r - R - (h - 0.5) * 0.06;
		float an = pow(0.5 + 0.5 * sin((r + (h - 0.5) * 0.3) * 24.0 - t * 1.2), 2.0);
		vec3 ne = mix(c0, mix(c1, c1.bbr, smoothstep(0.55, 0.95, h) * 0.35), smoothstep(0.22, 0.80, h * 0.75 + an * 0.30 + (s - 0.5) * 0.3)) * (0.55 + 1.0 * s) * exp(-max(d, 0.0) * 0.75);
		vec3 di = mix(c2, c1, smoothstep(0.0, 1.0, r / max(R, 0.05)) * 0.55) * (0.62 + 0.45 * s);
		col = mix(di, ne, smoothstep(-0.02, 0.05, d)); col += c2 * exp(-abs(d) * 30.0) * 0.5;
		float gi = fract(sin(dot(floor(p * 170.0), vec2(41.3, 289.1)) + semilla) * 9137.3); col += c3 * step(0.9965, gi) * (0.3 + h) * smoothstep(0.0, 0.2, d);
		vec2 ap = abs(p); nuc = 0.0035 / (ap.x * ap.x * 0.05 + ap.y * ap.y * 14.0 + 0.0016) * 0.18 + 0.0035 / (ap.y * ap.y * 0.05 + ap.x * ap.x * 14.0 + 0.0016) * 0.18;
		nuc *= exp(-r * 3.2); nuc += 0.004 / (r * r + 0.003);
	} else {                                           // materia lanzada a toda velocidad
		float lr = log(r + 0.04);
		vec2 q = vec2(a * 5.0, lr * 0.13 - t * 0.10) + semilla; q.x += (n3(vec2(a * 2.0, lr * 0.10 - t * 0.05) + semilla).b - 0.5) * 0.10;
		vec3 n = n3(q); vec3 m = n3(q * vec2(4.0, 1.7) + 0.31); vec3 l = n3(vec2(a * 2.0, lr * 0.06 - t * 0.04) + semilla + 0.4);
		float x = r / R; float ch = n.b * 0.50 + m.b * 0.40 + l.b * 0.52;
		float fr = 1.0 - smoothstep(0.55, 1.5, x - (l.b - 0.5) * 1.3);
		col = mix(c0, c1, smoothstep(0.42, 0.80, ch) * fr); col = mix(col, c2, smoothstep(0.68, 1.02, ch + (1.0 - x) * 0.25) * fr);
		col = mix(col, c3, smoothstep(0.92, 1.25, ch + (1.0 - x) * 0.45) * fr);
		col *= 0.55 + 0.9 * m.b; nuc = 0.030 * R / (r * r + 0.02) * (0.6 + 0.8 * l.b);
	}
	col += c3 * min(nuc, 3.0);
	col += mix(c2, c3, 0.6) * chispas(p, a, r, 0.06 + 0.10 * destello) * smoothstep(0.10, 0.5, r) * 0.75;
	// destello: el centro se quema y la luz lo invade todo
	float q2 = destello * destello; col = mix(col, c3 * 4.0, clamp(q2 * exp(-r * mix(3.2, 0.25, q2)) * 1.6, 0.0, 1.0)); col += mix(c2, c3, 0.5) * destello * exp(-r * 1.4) * 0.6;
	col *= luz * (1.0 - 0.24 * dot((UV - 0.5) * 1.5, (UV - 0.5) * 1.5)); col *= 1.0 + grano * 0.10;
	col *= 1.12; col = (col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14);
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
