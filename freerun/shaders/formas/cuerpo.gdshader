shader_type spatial;
// El cuerpo en las formas de ORIGINS, por encima de la piel, la ropa y el pelo.
//   dominado 0 = BASE: se ve a la persona; la energía recorre los pliegues, las vendas y las manos
//   dominado 1 = DOMINADO: el cuerpo entero es energía, sin rostro
//   oscura 0 = ancestral (oro) · 1 = materia oscura (negro y violeta)
// El mapa de cada prenda lo dibuja tools/formas/mapas.py: R hilos · G ramas · B distancia al pecho · A emblema / correas / vendas
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_burley;
uniform float k : hint_range(0.0, 1.0) = 0.0;
uniform float oscura : hint_range(0.0, 1.0) = 0.0;
uniform float nova : hint_range(0.0, 1.0) = 0.0;       // súper nova: obsidiana con filamentos de oro y cantos violeta
uniform float dominado : hint_range(0.0, 1.0) = 0.0;
uniform float pulso = 0.0;
uniform vec3 pecho = vec3(0.0);
uniform vec3 cabeza = vec3(0.0);
uniform vec3 mano_l = vec3(0.0);
uniform vec3 mano_r = vec3(0.0);
uniform sampler2D mapa : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D hebras : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float con_hebras = 0.0;
uniform int pieza = 0;                    // 0 piel · 1 camiseta · 2 pantalón · 3 zapatillas · 4 pelo · 5 ojos
// La ropa que lleve puesta: su logo (tal como lo coloca su propio sombreado), sus costuras y sus bordes
uniform sampler2D logo : hint_default_black, filter_linear_mipmap_anisotropic;
uniform sampler2D mapa_m : hint_default_black, filter_linear_mipmap_anisotropic;
uniform vec4 zona_p = vec4(-9.0, -9.0, 1.0, 0.0);
uniform vec4 zona_e = vec4(-9.0, -9.0, 1.0, 0.0);
uniform float bordado = 0.0;
uniform float delante = 0.004;            // m: la ropa y el pelo dibujan su profundidad adelantada; la capa va por encima
varying vec3 w;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += NORMAL * 0.0012;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - delante / max(length(v.xyz), 0.2)), 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}
// x = dentro del logo · y = resplandor alrededor
vec2 marca(vec2 uv, vec4 r) {
	vec2 q = (uv - r.xy) / (r.z * vec2(1.0, bordado > 0.5 ? (r.w > 0.0 ? r.w : 0.43) : 1.0)) + 0.5;
	vec2 f = smoothstep(vec2(-0.16), vec2(0.0), q) * smoothstep(vec2(1.16), vec2(1.0), q);
	vec2 c = clamp(q, 0.0, 1.0);
	vec4 a = texture(logo, c), b = textureLod(logo, c, 4.5);
	float en = step(0.0, q.x) * step(q.x, 1.0) * step(0.0, q.y) * step(q.y, 1.0);
	return vec2(bordado > 0.5 ? a.a : a.r, bordado > 0.5 ? b.a : b.r) * vec2(en, f.x * f.y);
}
void fragment() {
	float pelo = smoothstep(0.25, 0.45, mix(1.0, texture(hebras, UV).g, con_hebras));
	float n1 = texture(ruido, vec2(w.x + w.z, w.y) * 1.3 + vec2(0.0, -TIME * 0.25)).r;
	float borde = k * 2.6 - distance(w, pecho) + (n1 - 0.5) * 0.34;      // avanza desde el pecho
	float m = smoothstep(0.0, 0.05, borde) * step(0.001, k);
	float quema = m * (1.0 - smoothstep(0.05, 0.22, borde)) * step(k, 0.995);
	float ca = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fr = pow(1.0 - ca, 2.6);

	// la tira que cierra la costura del costado salta de un borde al otro de la textura: ahí no se lee el dibujo (salía un parche plano en la axila)
	float salto = step(1.9 * (length(dFdx(VERTEX)) + length(dFdy(VERTEX))), length(dFdx(UV)) + length(dFdy(UV))) * ((pieza == 1 || pieza == 2) ? 1.0 : 0.0);
	vec4 mp = texture(mapa, UV) * (1.0 - salto);
	float con = pieza <= 3 ? 1.0 : 0.0;
	float viaje = pow(0.5 + 0.5 * sin(mp.b * 21.0 - TIME * 6.5 + n1 * 3.0), 3.0);      // la luz sale del pecho hacia pies y manos
	float salta = smoothstep(0.44, 0.64, texture(ruido, UV * 1.7 + vec2(TIME * 0.21, -TIME * 0.17)).r);
	float ancho = textureLod(mapa, UV, 4.2).r * (1.0 - salto);                                         // resplandor ancho alrededor de los hilos
	float hilo = con * (pow(mp.r, 6.0) * 1.25 + pow(mp.r, 18.0) * 1.6) * (0.38 + 1.35 * viaje);
	float rama = con * pow(mp.g, 7.0) * (0.10 + salta * 1.25);
	float halo = con * (pow(mp.r, 2.0) * 0.42 + ancho * 0.42 + pow(mp.g, 2.5) * 0.18 * salta) * (0.55 + 0.75 * viaje);
	float mano = pieza == 0 ? max(smoothstep(0.20, 0.06, distance(w, mano_l)), smoothstep(0.20, 0.06, distance(w, mano_r))) : 0.0;
	float bajo = pieza == 2 || pieza == 3 ? smoothstep(0.62, 0.95, mp.b) : 0.0;        // de la rodilla al pie, más encendido

	vec3 oro = vec3(0.84, 0.35, 0.036), calido = vec3(1.0, 0.64, 0.22);
	vec3 violeta = vec3(0.50, 0.085, 1.0), lila = vec3(0.90, 0.62, 1.0);
	vec3 c1 = mix(oro, violeta, oscura), c2 = mix(calido, lila, oscura);

	// ---------- BASE ----------
	float e = hilo * 1.5 + rama * 0.75;
	vec3 em = c2 * (hilo * 1.5 + rama * 0.7) + c1 * (hilo * 1.0 + rama * 1.2 + halo * (0.95 + 1.1 * bajo));
	float al = clamp(e + halo * 0.5, 0.0, 1.0);
	float canto = fr * mix(0.85, 0.75, oscura) * (pieza == 4 ? mix(0.10, 0.30, oscura) : (pieza == 0 && mano < 0.05 && mp.a < 0.1 ? 0.35 : 1.0));
	em += c1 * canto * 1.45 + c2 * pow(fr, 2.2) * 0.7 + c1 * bajo * (0.10 + 0.30 * n1) * mix(1.0, 0.6, oscura);
	al = max(max(al, canto * 0.75), bajo * 0.35);
	vec3 tela = vec3(0.0);
	if (pieza == 1 || pieza == 2) {                       // la prenda que lleve: logo encendido, costuras y bordes de luz
		vec2 lg = max(marca(UV, zona_p), marca(UV, zona_e)) * (1.0 - salto);
		float brillo = pow(0.5 + 0.5 * sin((w.x + w.z) * 9.0 + w.y * 15.0 - TIME * 4.2), 14.0);      // un reflejo que la recorre
		float chisp = smoothstep(0.60, 0.72, texture(ruido, UV * 9.0 + vec2(TIME * 0.13, -TIME * 0.19)).r);
		float costura = smoothstep(0.35, 0.8, texture(mapa_m, UV).b) * (1.0 - salto);
		float orilla = pow(mp.a, 1.6), filo = smoothstep(0.62, 0.90, mp.a);
		float marco = clamp(lg.y * 2.2, 0.0, 1.0) * (1.0 - lg.x);
		em *= 1.0 - 0.8 * lg.x;                              // sobre el logo no cruzan hilos: se lee entero
		em += c1 * (lg.x * (1.15 + 0.35 * pulso) + marco * 0.75) + c2 * (lg.x * (0.55 + 1.4 * brillo + 0.9 * chisp));
		em += c1 * (orilla * 0.55 + costura * 0.50) + c2 * (filo * (0.55 + 1.6 * brillo + 0.9 * chisp) + costura * (0.10 + 1.1 * brillo));
		al = max(al, max(max(lg.x * 0.97, marco * 0.55), max(filo * 0.95, max(orilla * 0.4, costura * 0.7))));
	} else if (pieza == 0) {                              // antebrazos: vueltas de energía enrolladas en la piel
		float v = smoothstep(0.16, 0.30, mp.a);
		float ranura = v * smoothstep(0.70, 0.42, mp.a);
		tela = mix(vec3(0.26, 0.125, 0.040), vec3(0.030, 0.018, 0.050), oscura) * v;
		em += v * (c1 * (ranura * 1.7 + 0.12 + fr * 0.8) + c2 * ranura * (0.25 + viaje));
		al = max(al, v * 0.66);
		float piel_m = mano * (1.0 - v);                    // manos: brasa dorada / sombra violeta
		tela = mix(tela, mix(vec3(0.34, 0.16, 0.045), vec3(0.030, 0.020, 0.050), oscura), piel_m);
		em += piel_m * (c1 * (0.20 + 0.45 * n1 + fr * 1.3) + c2 * (fr * 0.7 + hilo * 1.2));
		al = max(al, piel_m * 0.85);
	}
	if (pieza == 5) { em = mix(vec3(1.5, 0.75, 0.16), vec3(0.9, 0.22, 1.7), oscura); al = 1.0; }

	// ---------- DOMINADO ----------
	float cab = smoothstep(0.34, 0.06, distance(w, cabeza));
	float casco = nova * smoothstep(0.235, 0.17, distance(w, cabeza));
	vec3 esf = normalize((VIEW_MATRIX * vec4(w - cabeza, 0.0)).xyz);
	ca = mix(ca, clamp(abs(dot(esf, VIEW)), 0.0, 1.0), casco); fr = pow(1.0 - ca, 2.6);      // súper nova: la cabeza es una máscara lisa, sin rasgos
	float n2 = texture(ruido, vec2(w.x - w.z, w.y * 0.7) * 2.3 + vec2(0.0, -TIME * 0.42)).r;
	float fuego = smoothstep(0.42, 0.74, n1 * 0.55 + n2 * 0.45);
	float fl = pow(1.0 - ca, 1.5);
	// filamentos que suben por todo el cuerpo: dos tramas de líneas finas que se cruzan
	float f1 = texture(ruido, vec2((w.x + w.z) * 1.15 + w.y * 0.45, w.y * 0.42 - TIME * 0.10)).r;
	float f2 = texture(ruido, vec2((w.x - w.z) * 1.35 - w.y * 0.50, w.y * 0.50 - TIME * 0.14 + 0.37)).r;
	float flujo = exp(-pow(abs(f1 - 0.50) * 70.0, 2.0)) + exp(-pow(abs(f2 - 0.47) * 80.0, 2.0)) + 0.6 * exp(-pow(abs(f1 - 0.62) * 80.0, 2.0)) + 0.6 * exp(-pow(abs(f2 - 0.60) * 80.0, 2.0));
	flujo *= 0.35 + 0.9 * smoothstep(0.4, 0.7, n2);
	vec3 d_a = vec3(0.30, 0.105, 0.018) * (0.75 + 0.9 * fuego) + oro * (fuego * 0.42 + halo * 1.9 + fl * 1.15) + calido * (hilo * 2.0 + rama * 1.6 + flujo * 1.0 + fl * fl * 1.3)
		+ vec3(1.0, 0.72, 0.30) * (cab * (0.42 + 0.6 * fuego + 0.15 * pulso) + bajo * (0.25 + 0.75 * fuego));
	vec2 s = SCREEN_UV * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0) * 2.1;
	float g1 = texture(ruido, s + vec2(TIME * 0.02, -TIME * 0.03)).r;
	float estrella = smoothstep(0.79, 0.86, texture(ruido, s * 9.0).r);
	vec3 d_o = vec3(0.006, 0.002, 0.012) + vec3(0.17, 0.02, 0.42) * smoothstep(0.52, 0.84, g1) * 0.55 + lila * estrella * 0.7
		+ violeta * (halo * 1.35 + fl * fl * 1.5) + lila * (hilo * 1.7 + rama * 1.4 + pow(fr, 2.0) * 1.1) + mix(violeta, lila, 0.35) * flujo * 0.75 + violeta * cab * fuego * 1.3;
	float vio = smoothstep(0.50, 0.66, texture(ruido, vec2(w.x * 0.9 + w.z * 0.5, w.y * 0.45 + 0.2)).r);      // dónde manda el violeta
	vec3 nv1 = mix(oro, violeta, vio), nv2 = mix(calido, lila, vio);
	vec3 d_n = vec3(0.022, 0.010, 0.006) + vec3(0.30, 0.10, 0.018) * fuego * 0.28 + calido * estrella * 0.5
		+ nv1 * (halo * 2.0 + fl * fl * 1.5 + bajo * smoothstep(0.35, 0.8, fuego) * 1.3) + calido * bajo * flujo * 1.2 + nv2 * (hilo * 2.6 + rama * 1.8 + flujo * 1.0 + pow(fr, 1.7) * 1.25)
		+ oro * mano * (0.5 + 1.3 * fuego) * 0.9 + calido * mano * fl * 0.9;
	d_n = mix(d_n, vec3(0.018, 0.008, 0.005) + oro * (fl * fl * 1.5 + 0.10 * fuego) + calido * pow(fr, 1.3) * 1.5, casco);
	vec3 d = mix(mix(d_a, d_o, oscura), d_n, nova);
	float paso = smoothstep(0.0, 0.16, dominado * 2.7 - (1.0 - mp.b * con) * 0.25 - (n1 - 0.3) * 0.35) * step(0.001, dominado);
	float q2 = paso * (1.0 - paso) * 4.0 * step(dominado, 0.99);

	ALBEDO = mix(tela, vec3(0.0), paso);
	ROUGHNESS = 0.8;
	SPECULAR = 0.15 * (1.0 - paso);
	EMISSION = mix(em, d, paso) + c2 * (quema * 2.6 + q2 * 2.0) + mix(vec3(1.0, 0.80, 0.45), vec3(0.72, 0.34, 1.0), oscura) * smoothstep(0.15, 0.5, dominado) * smoothstep(0.95, 0.55, dominado) * 2.4 * m;
	ALPHA = m * max(mix(al, 1.0, paso), quema) * pelo;
}
