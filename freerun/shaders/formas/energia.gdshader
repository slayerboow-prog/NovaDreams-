shader_type spatial;
// El cuerpo hecho de energía: modo dominado (ancestral / oscura) y súper nova. Sustituye a la piel y la ropa mientras dura.
// CUSTOM0: cuatro campos cuyas curvas de nivel recorren los músculos · COLOR: distancia al pecho, surco entre músculos, mano, altura
render_mode unshaded, fog_disabled, cull_back, depth_draw_opaque;
uniform float oscura = 0.0;
uniform float nova = 0.0;
uniform float brote = 0.0;                 // recién salido: al rojo blanco, y se enfría
uniform float pulso = 0.0;
uniform vec3 pecho = vec3(0.0);
uniform vec3 mano_l = vec3(0.0);
uniform vec3 mano_r = vec3(0.0);
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec4 c4;
varying vec3 w;
void vertex() {
	c4 = CUSTOM0;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
// polvo de estrellas: puntos redondos en una rejilla, nunca parches
float polvo(vec2 p, float cuantos) {
	vec2 c = floor(p), f = fract(p) - 0.5; float h = fract(sin(dot(c, vec2(12.98, 78.23))) * 43758.5);
	vec2 o = (vec2(h, fract(h * 57.3)) - 0.5) * 0.5;
	return exp(-dot(f - o, f - o) * 70.0) * step(1.0 - cuantos, fract(h * 91.7));
}
// líneas en los niveles de un campo, con el ancho medido en píxeles y en metros: finas de lejos, nítidas de cerca
float hilos(float f, float n, float fase, float ancho, float pix) {
	float x = f * n + fase;
	float d = abs(fract(x) - 0.5) / max(fwidth(x), 1e-4);            // px hasta la línea
	float a = max(ancho / pix, 0.85);
	return exp(-d * d / (a * a)) * smoothstep(0.55, 0.20, fwidth(x));
}
void fragment() {
	float pix = length(dFdx(VERTEX)) * 0.7 + length(dFdy(VERTEX)) * 0.7;       // m por píxel
	vec3 N = normalize(NORMAL);
	float ca = clamp(dot(N, VIEW), 0.0, 1.0);
	float fl = 1.0 - ca, fr = pow(fl, 2.6);
	// LUZ: una principal arriba a la izquierda, un contraluz fuerte detrás a la derecha y el resplandor del suelo. Lo demás, en sombra
	vec3 arr = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float prin = clamp(dot(N, normalize(vec3(-0.62, 0.10, 0.62) + arr * 0.62)), 0.0, 1.0);
	float suelo = clamp(dot(N, -arr), 0.0, 1.0);
	float contra = fr * (0.22 + 1.25 * smoothstep(-0.15, 0.75, dot(N, normalize(vec3(0.85, 0.0, -0.25) + arr * 0.30)))) + fr * 0.55 * smoothstep(0.1, 0.9, dot(N, normalize(vec3(-0.9, 0.0, 0.0) + arr * 0.35)));
	float vol = pow(prin, 1.35);                                                  // 0 sombra · 1 luz
	float hondo = smoothstep(0.47, 0.66, COLOR.g);                                // el valle entre dos músculos: oscuro…
	float surco = smoothstep(0.66, 0.97, COLOR.g);                                // …con un filo de luz en el fondo
	float oclu = 1.0 - 0.72 * hondo;
	float fase = COLOR.r;
	float n1 = texture(ruido, vec2(w.x + w.z, w.y * 0.7) * 1.5 + vec2(0.0, -TIME * 0.30)).r;
	float n2 = texture(ruido, vec2(w.x - w.z, w.y * 0.8) * 3.4 + vec2(0.3, -TIME * 0.52)).r;
	float fuego = smoothstep(0.40, 0.76, n1 * 0.58 + n2 * 0.42);
	// energía DENTRO del cuerpo: dos capas que se desplazan con la mirada, así se ve fondo y no una calcomanía
	vec3 vw = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec3 d1 = w - vw * 0.055 / max(ca, 0.35), d2 = w - vw * 0.13 / max(ca, 0.35);
	float i1 = texture(ruido, vec2(d1.x + d1.z * 0.8, d1.y * 0.55) * 2.6 + vec2(0.0, -TIME * 0.16)).r, i2 = texture(ruido, vec2(d2.x - d2.z * 0.8, d2.y * 0.55) * 1.9 + vec2(0.4, -TIME * 0.11)).r;
	float venas = exp(-pow(abs(i1 - 0.5) * 26.0, 2.0)) * 0.9 + exp(-pow(abs(i2 - 0.5) * 20.0, 2.0)) * 0.55;
	float nucleo = smoothstep(0.46, 0.80, i2) * ca;
	float viaje = pow(0.5 + 0.5 * sin(fase * 20.0 - TIME * 5.0 + n1 * 3.0), 4.0);
	vec4 c = c4 + (vec4(n1, n2, n1, n2) - 0.5) * vec4(0.16, 0.16, 0.07, 0.20);
	// pocos trazos y con vida propia: nacen, engordan y mueren a lo largo del músculo
	float vive1 = smoothstep(0.40, 0.66, texture(ruido, c4.yz * 0.16 + fase * 0.34 + TIME * 0.02).r), vive2 = smoothstep(0.43, 0.68, texture(ruido, c4.zw * 0.18 - fase * 0.40 + TIME * 0.03).r);
	float g1 = hilos(c.x, 2.3, TIME * 0.05, 0.0010 + 0.0042 * vive1, pix) * vive1, g2 = hilos(c.w, 2.0, -TIME * 0.04, 0.0010 + 0.0036 * vive2, pix) * vive2;
	float f1 = hilos(c.y, 3.6, TIME * 0.07, 0.0012, pix) * vive2 * vive2;
	float luz_l = 0.34 + 1.25 * vol + 1.0 * viaje;                               // los trazos también están iluminados: en la sombra casi se apagan
	float trazo = (g1 + g2) * luz_l, fino = f1 * luz_l;
	float cerca = (exp(-abs(fract(c.x * 2.3 + TIME * 0.05) - 0.5) * 8.0) * vive1 + exp(-abs(fract(c.w * 2.0 - TIME * 0.04) - 0.5) * 8.0) * vive2) * luz_l;
	vec3 refl = reflect(-VIEW, N);
	float esp = pow(clamp(dot(refl, normalize(vec3(-0.55, 0.05, 0.55) + arr * 0.70)), 0.0, 1.0), 26.0) + 0.45 * pow(clamp(dot(refl, normalize(vec3(0.75, 0.0, 0.35) + arr * 0.25)), 0.0, 1.0), 12.0);
	float cab = smoothstep(0.865, 0.905, COLOR.a), piel = 1.0 - cab;
	float baja = smoothstep(0.66, 0.99, fase);
	float mano = max(COLOR.b, max(smoothstep(0.22, 0.08, distance(w, mano_l)), smoothstep(0.22, 0.08, distance(w, mano_r))));
	vec3 oro = vec3(0.80, 0.320, 0.030), cal = vec3(1.0, 0.60, 0.185), vio = vec3(0.42, 0.055, 1.0), lil = vec3(0.86, 0.56, 1.0);

	// ANCESTRAL: metal al rojo. Sombra de brasa oscura, luz de ámbar, oro en los cantos
	vec3 a = mix(vec3(0.060, 0.016, 0.003), vec3(0.34, 0.120, 0.020), vol) * oclu * (0.55 + 0.9 * fuego) + oro * (venas * 0.42 + nucleo * 0.30) * (0.45 + 0.75 * ca) + oro * (surco * (0.55 + 0.9 * viaje) + cerca * 0.22 + suelo * 0.42)
		+ cal * (trazo * 1.0 + fino * 0.45 + surco * surco * 0.45 + contra * 1.5 + fr * 0.35 + esp * 0.22) + vec3(0.90, 0.44, 0.10) * (cab * (0.22 + 0.55 * vol + 0.4 * fuego) + baja * (0.10 + 0.8 * fuego) + mano * (0.10 + 0.4 * fuego));
	a *= vec3(1.0, 0.86, 0.80) * 0.95 / (0.95 + max(a.r, 0.0) * 0.75);      // oro viejo: donde se suma mucha luz no se va al amarillo
	// OSCURA: vacío. Solo se ve lo que la luz violeta toca
	vec3 o = mix(vec3(0.001, 0.0, 0.003), vec3(0.020, 0.004, 0.055), vol) * oclu + vio * (venas * 0.10 + nucleo * 0.07) * ca + vio * (surco * (0.10 + 0.9 * viaje) * 0.55 + cerca * 0.10 + suelo * 0.16)
		+ mix(vio, lil, 0.45) * (trazo * 0.42 + fino * 0.10) + lil * (contra * 1.25 + (g1 + g2) * viaje * 0.9) + vio * (fl * fl * 0.75 + baja * fuego * 1.1 + mano * fuego * 0.5)
		+ vec3(0.85, 0.75, 1.0) * polvo(vec2(d1.x + d1.z, d1.y) * 48.0, 0.10) * 1.2 * ca;      // dentro se ven estrellas
	// SÚPER NOVA: obsidiana pulida, oro derretido en los surcos; el contraluz pasa del oro al violeta
	float lado = smoothstep(-0.25, 0.45, N.x + (texture(ruido, vec2(w.x * 0.8 + w.z * 0.5, w.y * 0.40 + 0.2 + TIME * 0.015)).r - 0.5) * 1.6);
	vec3 q1 = mix(oro, vio, lado), q2 = mix(cal, lil, lado);
	vec3 s = mix(vec3(0.001, 0.0, 0.002), vec3(0.020, 0.008, 0.008), vol) * oclu + (vec3(0.20, 0.03, 0.55) * nucleo * 0.07 + vec3(0.80, 0.27, 0.03) * venas * 0.06) * (0.35 + 0.8 * ca) * piel + vec3(1.0, 0.36, 0.045) * (surco * (0.16 + 0.45 * viaje) + cerca * 0.05) * piel + vec3(1.0, 0.42, 0.08) * suelo * 0.32
		+ q2 * (contra * 1.15 + trazo * 0.10 * piel) + q1 * cerca * 0.06 * piel + cal * polvo(vec2(d1.x + d1.z, d1.y) * 48.0, 0.10) * 1.0 * ca + q1 * fl * fl * 0.35 + cal * (surco * surco * 0.16 * piel + fino * 0.10 * piel + baja * fuego * 1.0) + vec3(1.0, 0.66, 0.34) * esp * 0.26 + oro * mano * fuego * 0.8;
	float nz = smoothstep(0.55, 0.95, ca);
	s += cal * nova * cab * (1.0 - nz) * pow(fl, 1.4) * 0.9;
	vec3 x = mix(mix(a, o, oscura), s, nova);
	x += mix(vec3(1.0, 0.62, 0.22), vec3(0.72, 0.34, 1.0), oscura) * brote * (1.6 + 1.6 * fuego);
	ALBEDO = x;
}
