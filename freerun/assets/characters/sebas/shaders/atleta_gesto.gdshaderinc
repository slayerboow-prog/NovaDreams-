// Gestos de la cara, en medidas de reposo (m). a_reposo / de_reposo los pone AtletaMirada con la cabeza de cada fotograma.
uniform mat4 a_reposo = mat4(1.0);
uniform mat4 de_reposo = mat4(1.0);
// Boca, labios, comisuras, mejillas y mentón: seis formas sacadas de una cara real hablando (columna = forma; fila 0 = cara y labio
// de arriba, fila 1 = labio de abajo y mentón), por posición de reposo
uniform sampler2D habla : filter_linear, repeat_disable;
uniform sampler2D risa : filter_linear, repeat_disable, hint_default_transparent;      // columnas: risa y sonrisa suave · filas: labio de arriba y de abajo. Lleva los bordes de los labios a donde están en las fotos, con su grosor
uniform vec4 forma_a = vec4(0.0);
uniform vec2 forma_b = vec2(0.0);
uniform float hay_cara = 0.0;
const float FMAX[6] = {0.016705, 0.008122, 0.005540, 0.004103, 0.003000, 0.005107};
uniform vec4 labios = vec4(0.0);     // x redondos · y sube el de arriba · z baja el de abajo (negativo: lo muerden los dientes) · w apretados
uniform vec2 fiera = vec2(0.0);      // calcado de sus fotos de esfuerzo: x dientes apretados · y grito
uniform float suelta = 0.0;           // 1 = boca abierta: cada labio recupera el sitio que cede en reposo para tocar al otro
uniform vec3 cara = vec3(0.0);       // x sonrisa (negativo: apretada) · y cejas arriba · z ceño
// la nariz y la boca no están en el centro exacto de la cara (medido en la malla): los gestos se miden desde su propio eje
float _eje(float y) { return y < 1.785 ? mix(-0.0017, -0.0045, smoothstep(1.752, 1.776, y)) : mix(-0.0045, -0.0033, smoothstep(1.795, 1.819, y)); }
// MÚSCULOS (CaraMusculos): cada celda es lo que mueve un músculo del lado izquierdo; el derecho se lee en espejo
uniform sampler2D musculos : filter_linear, repeat_disable;
uniform int mus_n = 0;
uniform vec3 mus[8];                 // músculo, fuerza izquierda, fuerza derecha
const float MMAX[16] = {0.00538, 0.00399, 0.00634, 0.00421, 0.00254, 0.00378, 0.00189, 0.00087, 0.00664, 0.00939, 0.00644, 0.00653, 0.00954, 0.01242, 0.00635, 0.00595};
vec3 _musculo(vec3 o, float mand) {
	float ox = o.x + 0.0038, ax = abs(ox), v = (1.90 - o.y) / 0.26;
	if (mus_n == 0 || ax > 0.079 || v < 0.0 || v > 1.0) { return vec3(0.0); }
	vec2 uv = clamp(vec2(ax / 0.08, v), vec2(0.0055, 0.0035), vec2(0.9945, 0.9965));
	float izq = smoothstep(-0.007, 0.007, ox); vec3 d = vec3(0.0);
	for (int i = 0; i < mus_n && i < 8; i++) {
		int m = int(mus[i].x + 0.5); float f = mix(mus[i].z, mus[i].y, izq) * MMAX[m]; vec2 t = (vec2(float(m % 8), float(2 * (m / 8))) + uv) / vec2(8.0, 4.0);
		vec3 q = textureLod(musculos, t, 0.0).rgb;
		if (m > 7 && mand > 0.01) { q = mix(q, textureLod(musculos, t + vec2(0.0, 0.25), 0.0).rgb, mand); }
		d += (q - 0.50196) * 2.0079 * f;
	}
	d.x *= sign(ox) * smoothstep(0.0, 0.004, ax);
	return d * smoothstep(0.03, 0.075, o.z);
}
float _g(float x, float s) { return exp(-x * x / (s * s)); }
uniform float pomulo = 0.0;          // al sonreír el volumen se va al pómulo, se hunde el surco y se vacía lo de al lado de la boca
float _mejilla(vec2 q) {              // cuánto sale (m) en cada punto; q = (|x|, y)
	vec2 a = (q - vec2(0.0405, 1.7920)) / vec2(0.0165, 0.0125), c = (q - vec2(0.0400, 1.7480)) / vec2(0.0125, 0.0150);
	vec2 i = vec2(0.0225, 1.7890), f = vec2(0.0385, 1.7690) - i, j = vec2(0.0385, 1.7690), h = vec2(0.0392, 1.7490) - j;      // surco: del ala de la nariz hacia fuera, y luego baja recto rodeando el bigote (dibujado por su dueño)
	float t = clamp(dot(q - i, f) / dot(f, f), 0.0, 1.0), u = clamp(dot(q - j, h) / dot(h, h), 0.0, 1.0), r = min(length(q - i - f * t), length(q - j - h * u)) / 0.0050; t = 0.5 * t + 0.5 * u;
	return 0.0046 * exp(-dot(a, a)) * smoothstep(0.021, 0.031, q.x) - 0.0006 * exp(-dot(c, c)) - 0.0027 * exp(-r * r) * (1.0 - 0.5 * t);
}
float ox_(vec3 o) { return o.x - _eje(o.y); }
vec3 gesto_normal(vec3 v, vec3 n) {
	if (hay_cara < 0.5 || (pomulo < 0.01 && mus_n == 0)) { return n; }
	vec3 o = (a_reposo * vec4(v, 1.0)).xyz;
	if (mus_n > 0 && o.y > 1.65 && o.y < 1.89 && o.z > 0.05) {      // la luz ve el pliegue: el relieve gira la superficie
		float md = o.y < 1.7520 - 0.035 * abs(o.x + 0.0038) ? 1.0 : 0.0; vec2 h = vec2(0.0022, 0.0);
		vec3 dx = (_musculo(o + h.xyy, md) - _musculo(o - h.xyy, md)) / (2.0 * h.x), dy = (_musculo(o + h.yxy, md) - _musculo(o - h.yxy, md)) / (2.0 * h.x);
		vec3 m = normalize(mat3(a_reposo) * n), g = vec3(dx.z + 0.6 * min(dx.x, 0.0) * sign(o.x), dy.z + 0.6 * min(dy.y, 0.0), 0.0);
		float fz = max(fiera.x, fiera.y);
		if (fz > 0.001) {
			float ax = abs(ox_(o));
			g.y += fz * 0.55 * sin((o.y + 5.0 * ax * ax) * 2094.0) * _g(ax, 0.0095) * _g(o.y - 1.8130, 0.0068);      // puente de la nariz: arrugas de lado a lado
			float su = ax - (0.0215 + 0.42 * (1.7890 - o.y));      // surco de la aleta a la comisura
			g.x += fz * 0.75 * sign(ox_(o)) * (su / 0.0026) * _g(su, 0.0026) * smoothstep(1.752, 1.762, o.y) * (1.0 - smoothstep(1.788, 1.796, o.y));
			g.x += fz * 0.55 * sign(ox_(o)) * ((ax - 0.0085) / 0.0020) * _g(ax - 0.0085, 0.0020) * _g(o.y - 1.8330, 0.0090);      // entrecejo
		}
		m = normalize(m - 1.3 * (g - m * dot(g, m)) * smoothstep(0.05, 0.09, o.z)); n = normalize(mat3(de_reposo) * m) * length(n);
	}
	if (pomulo < 0.01) { return n; }
	if (o.y < 1.69 || o.y > 1.84 || o.z < 0.05) { return n; }
	float ox = o.x - _eje(o.y); vec2 q = vec2(abs(ox), o.y); float e = 0.0007;
	vec3 g = vec3((_mejilla(q + vec2(e, 0.0)) - _mejilla(q - vec2(e, 0.0))) * sign(ox), _mejilla(q + vec2(0.0, e)) - _mejilla(q - vec2(0.0, e)), 0.0) / (2.0 * e) * pomulo;
	g *= 0.45 / max(0.45, length(g));      // con luz de lado el surco es un pliegue, no una raja
	vec2 k = vec2((o.x + 0.05166) / 0.1, (1.79 - o.y) / 0.09); float rr = smoothstep(0.30, 0.80, pomulo);
	if (rr > 0.0 && k.x > 0.02 && k.x < 0.98 && k.y > 0.02 && k.y < 0.98) {      // el bulto de cada labio también lo ve la luz
		float fi = o.y < 1.7485 ? 0.5 : 0.0; vec2 h = vec2(0.006, 0.0); k *= 0.5; h *= 1.0;
		g += 1.5 * rr * (1.0 - smoothstep(0.021, 0.029, abs(ox))) * vec3(textureLod(risa, k + vec2(h.x, fi), 0.0).b - textureLod(risa, k + vec2(-h.x, fi), 0.0).b, (textureLod(risa, k + vec2(0.0, fi - h.x), 0.0).b - textureLod(risa, k + vec2(0.0, fi + h.x), 0.0).b) * 1.11, 0.0) * 0.0321 / 0.0024;
	}
	vec3 m = normalize(mat3(a_reposo) * n);
	m = normalize(m - (g - m * dot(g, m)) * smoothstep(0.05, 0.09, o.z));
	return normalize(mat3(de_reposo) * m) * length(n);
}
vec3 gesto(vec3 v, float mand) {
	if (hay_cara < 0.5) { return v; }      // nada que mover o de lejos
	vec3 p = (a_reposo * vec4(v, 1.0)).xyz;
	if (p.y < 1.64 || p.y > 1.90 || p.z < 0.0) { return v; }
	vec3 o = p;
	float del = smoothstep(0.075, 0.12, o.z), ox = o.x - _eje(o.y), sx = sign(ox), ax = abs(ox);
	vec2 uv = vec2((0.08 - ox) / 0.16, (1.827 - o.y) / 0.16);
	if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
		uv = clamp(uv, vec2(0.006), vec2(0.994));
		vec3 d = vec3(0.0);
		float mb = mix(mand, 0.5, smoothstep(0.010, 0.026, ax));      // hacia la comisura los dos labios se mueven como una pieza: la boca abre en óvalo, sin pico
		for (int k = 0; k < 6; k++) {
			float c = k < 4 ? forma_a[k] : forma_b[k - 4];
			vec2 t = vec2((float(k) + uv.x) / 6.0, uv.y * 0.5);
			d += (mix(textureLod(habla, t, 0.0).rgb, textureLod(habla, t + vec2(0.0, 0.5), 0.0).rgb, mb) - 0.50196) * 2.0079 * FMAX[k] * c;
		}
		d.x = -d.x * (1.0 - 0.85 * smoothstep(0.031, 0.022, ax) * smoothstep(1.763, 1.771, o.y) * smoothstep(1.808, 1.797, o.y));   // el ala de la nariz se abre lo que en el vídeo (7 %); el signo, porque las formas se aprendieron en espejo
		if (d.z < 0.0) { d.z *= 1.0 - 0.75 * mand; }      // la mandíbula baja girando; no se mete hacia dentro
		p += d * smoothstep(0.03, 0.075, o.z);
	}
	{ float ma = _mejilla(vec2(ax, o.y)) * pomulo * smoothstep(0.05, 0.09, o.z);
	p += vec3(sx * 0.35, 0.10, 0.93) * ma; }
	// los lados del labio se afinan al abrir: el rojo se recoge hacia la unión, como en el vídeo
	{ float ds = 1.7520 - 0.035 * ax - o.y, la = smoothstep(0.009, 0.021, ax) * (1.0 - smoothstep(0.030, 0.038, ax)) * del * suelta;
	if (mand > 0.5) { p.y += 0.55 * clamp(ds, 0.0, 0.0085) * la * (1.0 - smoothstep(0.0085, 0.022, ds)); }
	else { p.y -= 0.30 * clamp(-ds, 0.0, 0.006) * la * (1.0 - smoothstep(0.006, 0.014, -ds)); } }
	// y se abre en U: el borde de dentro del labio de abajo baja también por los lados, no sólo en el centro
	p.y -= mand * 0.0011 * suelta * _g(max(abs(ax - 0.0125) - 0.002, 0.0), 0.0058) * _g(o.y - 1.7495, 0.0060) * del;
	// al sonreír el párpado de abajo sube y el ojo se achina
	p.y += mix(0.0051, 0.0057, suelta) * min(pomulo, 1.0) * _g(max(abs(ax - 0.031) - 0.006, 0.0), 0.011) * smoothstep(1.792, 1.803, o.y) * (1.0 - smoothstep(1.803, 1.812, o.y)) * del;
	// las comisuras suben de verdad (medido en el vídeo: 4 mm al abrir y otros 3 al sonreír), y con ellas el lado del labio de abajo
	{ float co = _g(max(abs(ax - 0.0270) - 0.003, 0.0), mand > 0.5 ? 0.0064 : 0.0085) * _g(o.y - 1.7490, 0.0125) * del;
	p.y += co * (0.0026 * suelta + 0.0034 * min(pomulo, 1.0)); p.x += sx * co * 0.0012 * min(pomulo, 1.0); }
	// labios: se frunce el aro entero, y cada labio se mueve por su lado con el volumen que tiene
	float aro = _g(ax, 0.030) * _g(o.y - 1.751, 0.018) * del, lab = smoothstep(0.029, 0.012, ax) * del;
	float ju = (mand > 0.5 ? -1.0 : 1.0) * (o.y - 1.7520 + 0.035 * ax) + 0.0010;      // distancia a la unión de los labios
	p.y += (mand > 0.5 ? -1.0 : 1.0) * 0.0029 * suelta * _g(max(ju, 0.0), 0.0057) * smoothstep(0.027, 0.012, ax) * smoothstep(0.138, 0.146, o.z);
	p.x -= ox * 0.46 * labios.x * aro;
	p.z += 0.0080 * labios.x * _g(ax, 0.018) * _g(o.y - 1.752, 0.012) * del;
	float su = lab * (1.0 - mand) * _g(o.y - 1.7560, 0.0095), in_ = lab * mand * _g(o.y - 1.7455, 0.0095);
	// sonrisa abierta: el labio de arriba sube y se estira, y enseña la fila de arriba (medido en el vídeo)
	float rie = min(pomulo, 1.0) * suelta, sub = (1.0 - mand) * smoothstep(0.036, 0.014, ax) * (1.0 - smoothstep(1.756, 1.774, o.y)) * smoothstep(0.110, 0.135, o.z);
	float filo = 1.0 - smoothstep(1.7500, 1.7600, o.y + 0.035 * ax);
	p.y += sub * (rie * mix(0.0016, 0.0088, filo) + 0.0016 * suelta * filo * (1.0 - rie)); p.z -= 0.0014 * rie * sub;
	p.y += 0.0044 * labios.y * su - 0.0046 * max(labios.z, 0.0) * in_;
	p += vec3(0.0, 0.0048, -0.0042) * max(-labios.z, 0.0) * in_;
	p.z += 0.0010 * max(labios.z, 0.0) * in_ - 0.0024 * labios.w * (su + in_);      // al apretar, el rojo se mete hacia dentro
	p.y += labios.w * (0.0016 * in_ - 0.0016 * su);
	{ float rr = smoothstep(0.30, 0.80, pomulo);
	float xx = ox * ox; p.z -= 0.0100 * rr * smoothstep(0.1640, 0.1614, o.z + 12.0 * xx + 9000.0 * xx * xx) * smoothstep(0.130, 0.140, o.z) * smoothstep(0.026, 0.020, ax) * _g(o.y - 1.7485, 0.012);      // el forro del labio queda por detrás: el labio monta por delante de los dientes
	vec2 k = vec2((o.x - (-0.05166)) / 0.1, (1.79 - o.y) / 0.09);
	if (rr > 0.0 && k.x > 0.0 && k.x < 1.0 && k.y > 0.0 && k.y < 1.0) {
		k = clamp(k, vec2(0.006), vec2(0.994)) * 0.5; float fi = mand > 0.5 ? 0.5 : 0.0;
		vec3 a = textureLod(risa, k + vec2(0.0, fi), 0.0).rgb, b = textureLod(risa, k + vec2(0.5, fi), 0.0).rgb;
		vec3 a2 = textureLod(risa, k + vec2(0.0, 0.5 - fi), 0.0).rgb, b2 = textureLod(risa, k + vec2(0.5, 0.5 - fi), 0.0).rgb;
		float fuera = smoothstep(0.0265, 0.0340, ax);      // pasada la comisura ya no hay dos labios: la mejilla se mueve de una pieza
		vec2 bk = min(k * 2.0, 1.0 - k * 2.0); float marco = smoothstep(0.0, 0.14, bk.x) * smoothstep(0.0, 0.10, bk.y);      // y el mapa se apaga antes de su borde
		p += (mix(mix(b, a, suelta), 0.5 * mix(b + b2, a + a2, suelta), fuera) - 0.50196) * 2.0079 * 0.016 * rr * marco * smoothstep(0.075, 0.10, o.z);
	} }
	float ce = smoothstep(1.8265, 1.8350, o.y) * (1.0 - smoothstep(1.850, 1.885, o.y)) * del;
	p.y += 0.0055 * ce * cara.y * mix(0.15, 1.1, smoothstep(0.012, 0.040, ax));
	float fr = smoothstep(1.829, 1.839, o.y) * (1.0 - smoothstep(1.848, 1.868, o.y)) * _g(ax - 0.015, 0.014) * del;
	p += vec3(-sx * 0.0026 * smoothstep(0.0, 0.01, ax), -0.0036, 0.0010) * fr * cara.z;
	p += _musculo(o, mand);
	float fz = max(fiera.x, fiera.y);
	if (fz > 0.001) {
		// ceja: baja de la cabeza hacia la nariz y casi recta, y se junta; el entrecejo se abulta
		float cj = smoothstep(1.8200, 1.8330, o.y) * (1.0 - smoothstep(1.846, 1.876, o.y)) * del;
		p.y -= fz * cj * (mix(0.0066, 0.0040, smoothstep(0.012, 0.050, ax)) + 0.0030 * _g(ax - 0.036, 0.013));
		p.x -= fz * 0.0030 * sx * cj * smoothstep(0.004, 0.012, ax) * (1.0 - smoothstep(0.022, 0.044, ax));
		p.z += fz * (0.0022 * _g(ax - 0.007, 0.0055) + 0.0010 * _g(ax, 0.016)) * _g(o.y - 1.8290, 0.0110) * del;
		// nariz: la piel del puente sube y se amontona, las aletas suben y se abren
		p.y += fz * 0.0026 * _g(ax, 0.012) * _g(o.y - 1.8060, 0.0100) * del;
		float al = _g(ax - 0.0165, 0.0070) * _g(o.y - 1.7830, 0.0090) * del;
		p.y += fz * 0.0036 * al; p.x += fz * 0.0024 * sx * al;
		// surco de la nariz a la boca: la mejilla sube y se echa encima
		float me = _g(ax - 0.0340, 0.0120) * _g(o.y - 1.7860, 0.0140) * del;
		p.y += fz * 0.0036 * me; p.z += fz * 0.0034 * me;
		p.y += fz * 0.0020 * _g(ax - 0.032, 0.014) * _g(o.y - 1.7990, 0.0055) * del;
		// apretando: labios en rectángulo. El de arriba sube parejo hasta los lados y el de abajo baja y se vuelca
		float an = smoothstep(0.034, 0.020, ax) * del;
		float ar = (1.0 - mand) * an * _g(max(o.y - 1.7560, 0.0), 0.0130), ab = mand * an * _g(min(o.y - 1.7430, 0.0), 0.0120);
		p.y += fiera.x * (0.0028 * ar + 0.0022 * ab); p.z += fiera.x * 0.0016 * ab;
		float cs = _g(ax - 0.0290, 0.0085) * _g(o.y - 1.7490, 0.0120) * del;
		p.x += sx * cs * (0.0042 * fiera.x - 0.0008 * fiera.y); p.y -= cs * 0.0014 * fiera.x;
		// gritando: óvalo alto
		p.y += fiera.y * (0.0016 * ar - 0.0050 * ab);
	}
	return (de_reposo * vec4(p, 1.0)).xyz;
}
