shader_type spatial;
// Cintas de energía que giran alrededor del cuerpo. Cada punto persigue al cuerpo con un poco de retraso: al correr se quedan atrás.
// Ancestral: haces de hilos de luz. Oscura: tinta negra deshilachada con el filo violeta.
render_mode unshaded, fog_disabled, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 pos[12];
uniform vec3 eje[12];
uniform vec3 lat[12];
uniform vec3 camara = vec3(0.0);
uniform vec3 cabeza = vec3(0.0);
uniform vec3 torso = vec3(0.0);
uniform float fuerza = 0.0;
uniform float oscura = 0.0;
uniform float dominado = 0.0;
uniform float nova = 0.0;                  // súper nova: unas de oro y otras de violeta
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying float vida;
varying float az;
varying float sobra;
varying float prof;                        // delante del cuerpo, fuerte; detrás, apagada: así se lee la profundidad
// COLOR: radio, altura, vueltas, inclinación · UV2: azar, desde qué fuerza aparece
vec3 punto(float u, vec4 c, float a, float t) {
	float x = clamp(u, 0.0, 1.0) * 10.9;
	int i = int(x); float f = fract(x);
	vec3 o = mix(pos[i], pos[i + 1], f), y = normalize(mix(eje[i], eje[i + 1], f)), s = normalize(mix(lat[i], lat[i + 1], f));
	vec3 z = cross(s, y);
	float giro = (a > 0.5 ? 1.0 : 1.0) * (t * (1.5 + a * 1.1)) + a * 41.0 - u * c.z * 2.0 * 6.2832;
	c.x *= mix(1.0, 0.46 + 0.42 * fract(a * 13.7), nova);      // súper nova: espirales ceñidas al cuerpo, no aros
	float r = c.x * (1.0 + 0.16 * sin(u * 7.0 + a * 23.0 + t * 0.9)) * mix(0.82, 1.12, u);
	float alto = (c.y - 0.5) * 2.2 + (u - 0.5) * (c.w - 0.5) * 1.8 + nova * (u - 0.5) * (1.5 * step(0.5, fract(a * 9.1)) + 0.55) + (0.10 + 0.14 * fract(a * 5.7)) * sin(giro + a * 9.0) + 0.05 * sin(u * 13.0 + t * 1.7);
	return o + s * cos(giro) * r + z * sin(giro) * r + y * alto;
}
void vertex() {
	float u = UV.x; az = UV2.x;
	vec3 p = punto(u, COLOR, az, TIME), q = punto(u + 0.012, COLOR, az, TIME), o = punto(u - 0.012, COLOR, az, TIME);
	vec3 tg = normalize(q - o + vec3(1e-5));
	vec3 cv = normalize(camara - p);
	vec3 cr = cross(tg, cv);
	float canto = length(cr);                                  // en la curva, vista de punta, se afina en vez de quebrarse
	vec3 lado = cr / max(canto, 0.001);
	float punta = smoothstep(0.0, 0.16, u) * smoothstep(1.0, 0.40, u);
	float an = mix(0.040, 0.062, oscura) * (0.55 + 0.9 * fract(az * 7.31)) * (0.04 + 0.96 * punta) * (1.0 + 0.35 * dominado) * mix(1.0, 0.80, nova) * smoothstep(0.5, 2.2, length(camara - p));      // junto a la cámara se estrecha: no hace de viga
	// en una curva cerrada la cinta no puede ser más ancha que la curva: así no se pliega en dientes de sierra
	vec3 ta = q - p, tb = p - o; ta -= cv * dot(ta, cv); tb -= cv * dot(tb, cv);
	float la = length(ta), lb = length(tb), gi = length(ta / max(la, 1e-5) - tb / max(lb, 1e-5));
	an = min(an, 0.45 * (la + lb) / max(gi, 0.02));
	p += lado * (UV.y - 0.5) * 2.0 * an * (1.0 + 0.30 * clamp((length(torso - camara) - length(p - camara)) / 0.75, -1.0, 1.0)) * smoothstep(0.02, 0.75, canto);
	sobra = clamp((fuerza - UV2.y) * 4.0, 0.0, 1.0);
	// en el modo base la cara manda: la cinta se abre antes de cruzarla
	vec3 cc = cabeza - camara; float lc = length(cc);
	float av = dot(p - camara, cc / lc);
	float cruza = length(p - camara - cc / lc * av) * lc / max(av, 0.1);
	float limpia = mix(smoothstep(0.17, 0.42, cruza), 1.0, step(lc + 0.12, av));
	cc = torso - camara; lc = length(cc); av = dot(p - camara, cc / lc);
	cruza = length(p - camara - cc / lc * av) * lc / max(av, 0.1);
	limpia *= mix(1.0, mix(mix(0.10, 1.0, smoothstep(0.20, 0.50, cruza)), 1.0, step(lc, av)), oscura * (1.0 - dominado));      // la tinta se abre por delante del pecho
	prof = clamp((lc - av) / 0.75, -1.0, 1.0);
	limpia *= smoothstep(0.34, 0.62, av / lc);                  // la que pasa pegada a la cámara se aparta
	vida = punta * sobra * limpia;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	if (sobra <= 0.0) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
}
void fragment() {
	float u = UV.x, v = UV.y * 2.0 - 1.0;
	float n = texture(ruido, vec2(u * 1.7 + az * 5.0 + TIME * 0.35, v * 0.16 + az)).r;
	float luz = 0.0, nucleo = 0.0;
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float c = 0.78 * sin(u * (5.0 + fi * 1.7) + fi * 2.1 + az * 17.0 + TIME * (0.5 + 0.2 * fi)) * (0.35 + 0.65 * u) * (1.0 - fi * 0.04);
		float d = abs(v - c);
		luz += exp(-d * d * 42.0) * (0.35 + 0.65 * fract(fi * 0.37 + az));
		nucleo += exp(-d * d * mix(420.0, 640.0, nova));
	}
	luz *= mix(1.0, 0.85, nova);
	float banda = pow(max(1.0 - abs(v), 0.0), 1.5);
	float corre = 0.55 + 0.9 * smoothstep(0.45, 0.75, n);
	float vi = nova * step(0.52, fract(az * 3.7));
	vec3 a = (mix(vec3(0.82, 0.33, 0.032), vec3(0.36, 0.055, 0.82), vi) * (luz * 0.55 + banda * banda * 0.10) + mix(vec3(1.0, 0.62, 0.20), vec3(0.66, 0.34, 0.90), vi) * nucleo + nova * mix(vec3(1.0, 0.72, 0.36), vec3(0.80, 0.52, 1.0), vi) * exp(-pow((u - 0.25 - 0.5 * fract(az * 5.3 + TIME * 0.05)) * 26.0, 2.0)) * exp(-v * v * 9.0) * 1.1) * corre * vida;
	// tinta: mechones negros que se abren y se rompen, con algún hilo violeta dentro
	float n3 = texture(ruido, vec2(u * 5.5 + az * 3.0 + TIME * 0.5, v * 0.45 + az * 2.0)).r;
	float mecha = smoothstep(0.30, 0.62, texture(ruido, vec2(u * 0.9 + az, v * 1.15 + 0.35 * (n - 0.5) + az * 3.0)).r + 0.16 * (1.0 - abs(v)));
	float rota = smoothstep(0.10, 0.32, (1.0 - abs(v)) * 0.85 * mecha + 0.25 * mecha - (1.0 - n3) * (0.42 + 0.75 * u) + 0.12);
	float filo = exp(-pow((v - 0.55 + 0.5 * (n - 0.5)) * 9.0, 2.0)) + 0.7 * exp(-pow((v + 0.30 + 0.9 * (n - 0.5) * u) * 11.0, 2.0)) * dominado;
	vec3 o = (vec3(0.42, 0.06, 1.0) * filo * 1.3 + vec3(0.92, 0.62, 1.0) * pow(filo, 5.0) * 1.0) * mix(0.14, 1.0, dominado) * corre;
	float pf = prof > 0.0 ? 1.0 + 0.35 * prof : 1.0 + 0.72 * prof;
	a *= pf; o *= pf;
	a *= 1.5 / (1.5 + max(a.r, a.b) * 0.55);                  // donde se juntan muchos hilos no se quema en blanco
	ALBEDO = mix(a, o * vida, oscura);
	ALPHA = mix(0.0, rota * 0.97 * smoothstep(0.0, 0.25, vida), oscura);
}
