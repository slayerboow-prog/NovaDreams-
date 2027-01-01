shader_type spatial;
// Piel del atleta: la luz se cuela bajo la superficie (el borde de la sombra se tiñe de rojo), poros, zonas más
// brillantes en frente, nariz y labios, y orejas que dejan pasar el sol. Vale también para el renderizador web.
uniform vec3 tono : source_color = vec3(1.0);
uniform sampler2D color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D mapa_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D mapa_m : hint_default_white, filter_linear_mipmap;   // R oclusión · G aspereza · B zonas finas
uniform float sucio = 0.0;
uniform vec3 polvo : source_color = vec3(0.6, 0.55, 0.48);
// (la mugre sale de un ruido calculado: con el mapa de poros la piel llega a 13 texturas, el tope en móvil antes de pisar la de sombras)
uniform sampler2D rostro : source_color, filter_linear_mipmap_anisotropic;      // la cara, en HD y con sus propias coordenadas (UV2)
uniform sampler2D rostro_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D rostro_ao : hint_default_white, filter_linear_mipmap;      // sombra propia de la cara, calculada de su forma
#include "res://assets/characters/sebas/shaders/atleta_gesto.gdshaderinc"
uniform sampler2D arrugas : hint_default_white, filter_linear_mipmap;      // R surcos al sonreír · G al levantar las cejas · B al fruncir (0,5 = ninguno), sacados de la cara real
uniform vec3 arruga = vec3(0.0);                     // cuánto se marcan
uniform sampler2D labio : source_color, filter_linear_mipmap_anisotropic, repeat_disable;      // piel real de los labios (fila de arriba: superior; de abajo: inferior), colocada según la forma del labio
uniform sampler2D labio_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec4 lab;      // posición de reposo y mandíbula
varying float fina;
uniform float labio_vivo = 1.0;                      // cuánto color (rosado cálido) se le da a la foto del labio
uniform float separados = 0.0;                       // labios abiertos: se va la sombra del roce
uniform float parpadeo = 0.0;                        // AtletaMirada: 0 abierto · 1 cerrado
uniform vec3 abajo = vec3(0.0, -1.0, 0.0);
uniform vec3 frente = vec3(0.0, 0.0, 1.0);
uniform sampler2D poros : filter_linear_mipmap_anisotropic, repeat_enable;      // microrrelieve de la piel, repetido: RG normal · B altura (1 = liso; baja en surcos y poros)
uniform float poro = 0.0;                            // cuánto se marca (0 sin el mapa: los paquetes antiguos no lo traen)
uniform vec3 poro_k = vec3(40.0, 6.0, 13.0);           // repeticiones en el cuerpo (UV), en la cara (UV2) y del pelo rapado (UV)
varying float hoyo;

float azar(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(azar(i), azar(i + vec2(1.0, 0.0)), f.x), mix(azar(i + vec2(0.0, 1.0)), azar(i + vec2(1.0, 1.0)), f.x), f.y);
}      // fondo de poro o surco: ahí no hay brillo
varying float cuero;      // cuero cabelludo bajo el pelo largo: no brilla
varying float grasa;      // brillo natural: frente, caballete y punta de la nariz, y pómulos
// inicio junta
float _junta(vec3 o) { float x = clamp(o.x, -0.0265, 0.0235) * 100.0; return (o.y - 1.7485) * 1000.0 - (((((((-0.055841) * x + (-0.012497)) * x + (0.502668)) * x + (-0.019915)) * x + (-0.772435)) * x + (0.507891)) * x + (-0.719840)); }      // mm por encima de la línea que divide los labios
// fin junta
// inicio salida (perfil122.py)
float _salida(vec3 o) {      // cuánto salió cada labio hacia delante: la textura del labio se coloca como si no hubiera salido
	float x = clamp(o.x, -0.0265, 0.0235) * 100.0, d = (o.y - 1.7485) * 1000.0 - (((((((-0.055841) * x + (-0.012497)) * x + (0.502668)) * x + (-0.019915)) * x + (-0.772435)) * x + (0.507891)) * x + (-0.719840)), s = abs(o.x + 0.00166) / 0.0265;
	float hu = max(((((0.001794) * x + (0.210607)) * x + (-0.629098)) * x + (-1.304797)) * x + (6.454154), 3.0), hl = max(((((-0.146984) * x + (-0.219370)) * x + (-0.412676)) * x + (0.615115)) * x + (10.205488), 3.0);
	return pow(clamp(1.0 - pow(s, 2.2), 0.0, 1.0), 1.4) * (0.0021 * smoothstep(0.2, 3.0, d) * (1.0 - smoothstep(0.55, 1.9, d / hu)) + 0.0022 * smoothstep(0.2, 3.4, -d) * (1.0 - smoothstep(0.45, 1.35, -d / hl)));
}
// fin salida
varying float forro;
varying vec3 puesta;      // dónde está ya puesto el labio (coordenadas de reposo)
varying float agua;      // brillo mojado del labio de abajo al reír
float _cara_dientes(float x) { float d = (clamp(x, -0.030, 0.030) + 0.0005) / 0.96 - 0.00012; d *= d; return 0.1637 - 12.0 * d - 9000.0 * d * d; }      // por dónde pasa la cara de delante de los dientes de arriba (el mismo arco que en atleta_mirada.gd)
uniform float baja = 0.0;      // al mirar abajo, el párpado de abajo cede con el ojo y hace su curva
float _cede(vec3 o) {      // curva calcada de su foto desde abajo (m, + baja): el centro cede con el ojo y el lagrimal queda alto
	bool der = o.x > -0.0033; float u = 1000.0 * (der ? 0.02527 - o.x : o.x + 0.03195), y = 1000.0 * (o.y - 1.8194);      // u (mm) crece hacia la nariz
	float ye = (der ? -4.2 : -5.0) + 1.1 * smoothstep(0.0, 7.0, u), h = y - ye;
	float al = der ? 1.4 : 3.3, ab = (der ? 1.55 : 1.45) * smoothstep(der ? -16.0 : -13.0, der ? -1.0 : 0.0, u) * (1.0 - smoothstep(4.5, 11.5, u)) - al * smoothstep(der ? 7.5 : 8.0, 14.5, u) - (der ? 0.55 * exp(-(u - 11.0) * (u - 11.0) / 7.0) : 0.0);
	float ar = -al * smoothstep(4.0, 14.5, u);
	float d = mix(ab * smoothstep(-13.0, -1.0, h), ar * (1.0 - smoothstep(1.0, 6.5, h)), smoothstep(0.8, 2.4, h));
	return 0.001 * d * (1.0 - smoothstep(15.5, 24.0, u)) * smoothstep(0.115, 0.135, o.z);
}
void vertex() {
	{ vec3 o = (a_reposo * vec4(VERTEX, 1.0)).xyz; float ax = abs(o.x); lab = vec4(o, 1.0 - COLOR.b);
	grasa = hay_cara < 0.5 ? 0.25 : clamp(0.75 * _g(o.y - 1.876, 0.022) * _g(ax, 0.045) + _g(ax, 0.012) * _g(o.y - 1.802, 0.026) + 0.65 * _g(ax - 0.042, 0.014) * _g(o.y - 1.803, 0.012), 0.0, 1.0) * smoothstep(0.06, 0.10, o.z); }
	cuero = hay_cara < 0.5 ? 0.0 : smoothstep(1.884, 1.900, (a_reposo * vec4(VERTEX, 1.0)).y);
	forro = hay_cara < 0.5 ? 0.0 : smoothstep(0.12, -0.10, (mat3(a_reposo) * NORMAL).z);      // mira hacia dentro de la boca
	NORMAL = gesto_normal(VERTEX, NORMAL);
	VERTEX = gesto(VERTEX, 1.0 - COLOR.b);
	if (hay_cara > 0.5 && lab.z > 0.13 && abs(lab.y - 1.747) < 0.015) { VERTEX -= mat3(de_reposo) * vec3(0.0, 0.0, 0.012) * COLOR.a * smoothstep(0.50, 0.12, COLOR.r) * smoothstep(0.30, 0.80, pomulo); }      // el forro de los labios se queda detrás al sonreír
	puesta = (a_reposo * vec4(VERTEX, 1.0)).xyz;      // COLOR.b: mandíbula
	VERTEX += (frente * 0.0016 - abajo * mix(0.0005, 0.0011, suelta)) * min(pomulo, 1.0) * (1.0 - parpadeo) * smoothstep(1.800, 1.810, lab.y) * (1.0 - smoothstep(1.8145, 1.8178, lab.y)) * exp(-(abs(lab.x + 0.0033) - 0.0286) * (abs(lab.x + 0.0033) - 0.0286) / 0.00013225) * smoothstep(0.10, 0.12, lab.z);      // y el borde de abajo sube un poco
	float par_ = parpadeo - min(pomulo, 1.0) * (1.0 - suelta) * (1.0 - parpadeo) * (lab.x > 0.0 ? 0.074 : 0.048);      // en la sonrisa suave el párpado de arriba no se cae (el del ojo claro, menos)
	if (hay_cara > 0.5 && baja > 0.0) { float ce_ = _cede(lab.xyz) * baja; VERTEX += abajo * ce_ - frente * 0.38 * max(ce_, 0.0); }
	VERTEX += (abajo * 0.0132 + frente * (0.0010 + 0.0040 * (1.0 - parpadeo))) * (1.0 - COLOR.g) * par_;      // COLOR.g: párpado
}
void fragment() {
	agua = 0.0; float une_ = 0.0, bj_ = 0.0, hueco_ = 0.0, borde_in = 0.0, panza = 0.0, dentro = 0.0, humedo = 0.0, grasa_l = 1.0; vec2 luv = vec2(0.0), ldx = vec2(0.0), ldy = vec2(0.0);
	vec3 m = texture(mapa_m, UV).rgb; vec3 raya = mix(vec3(1.0), mix(vec3(0.36, 0.235, 0.225), vec3(1.0), mix(COLOR.r, smoothstep(0.0, 0.45, COLOR.r), separados)), COLOR.a);      // entre los labios cerrados: sombra suave, no una línea negra
	ALBEDO = vec3(0.965, 0.985, 1.05) * mix(texture(color, UV).rgb, texture(rostro, UV2).rgb, COLOR.a) * tono * mix(vec3(1.0, 0.98, 0.97), vec3(1.0), smoothstep(0.0, 0.8, m.r)) * mix(mix(vec3(0.66, 0.42, 0.34), vec3(0.20, 0.075, 0.065), COLOR.a), vec3(1.0), mix(COLOR.r, smoothstep(0.0, 0.45, COLOR.r), COLOR.a * separados));
	// al abrir o sonreír se ve el borde de dentro de los labios: es rosado, no una raya oscura (la raya sólo es la sombra de la boca cerrada)
	{ vec2 q = (UV2 - vec2(0.503, 0.746)) / vec2(0.105, 0.026); float w0 = hay_cara * COLOR.a, wr = max(smoothstep(0.30, 0.80, pomulo), suelta), w = max(smoothstep(0.30, 0.80, pomulo), suelta) * (1.0 - smoothstep(0.75, 1.0, dot(q, q))) * COLOR.a;
	dentro = w * COLOR.a;
	float su_ = step(lab.w, 0.5), rec = 0.7 * (lab.z - _salida(lab.xyz) - 0.168) + mix(1.7475 - lab.y, lab.y - 1.7455, su_);
	float v = mix((rec + 0.012) / 0.028, (0.016 - rec) / 0.028, su_);
	luv = vec2((lab.x + 0.00166) / 0.060 + 0.5, clamp(v, 0.01, 0.99) * 0.5 + 0.5 * (1.0 - su_)); ldx = dFdx(luv); ldy = dFdy(luv);
	if (w0 > 0.001 && lab.z > 0.14 && abs(lab.x + 0.00166) < 0.0285 && v > -0.02 && v < 1.02) {
		vec4 l = textureGrad(labio, luv, ldx, ldy); humedo = l.a * w0;
		{ float lz_ = dot(l.rgb, vec3(0.30, 0.59, 0.11)); l.rgb = mix(l.rgb, max(mix(vec3(lz_), l.rgb, 1.0 + 0.10 * labio_vivo) * mix(vec3(1.0), vec3(1.07, 1.0, 0.94), labio_vivo), vec3(0.0)), smoothstep(0.55, 0.95, l.a)); }      // labio con sangre: rosado cálido, no malva apagado
		float roj = w0 * smoothstep(0.50, 0.66, (ALBEDO.r - ALBEDO.g) / max(ALBEDO.r, 0.004)) * smoothstep(0.0285, 0.0255, abs(lab.x + 0.00166)); ALBEDO = mix(ALBEDO, ALBEDO.r * vec3(0.90, 0.46, 0.34), 0.8 * roj);      // sin cerco rojo alrededor
		ALBEDO = mix(ALBEDO, l.rgb * raya, humedo);
		// al reír, el labio de abajo es un volumen aparte: su borde de arriba gira hacia los dientes y se queda en sombra
		{ float s_ = clamp((lab.x + 0.0030) / 0.0256, -1.0, 1.0), filo_ = mix(-0.0018, -0.0104, pow(abs(s_), 2.2)) - 0.0010 * s_;
		bj_ = rec - filo_; borde_in = lab.w * wr * humedo; float gira = smoothstep(-0.0008, 0.0030, rec - filo_); ALBEDO *= mix(vec3(1.0), mix(mix(vec3(0.86, 0.80, 0.80), vec3(0.90, 0.84, 0.85), smoothstep(0.35, 0.85, abs(s_))), vec3(1.0), gira), borde_in); panza = borde_in * smoothstep(0.0030, 0.0055, rec - filo_) * (1.0 - smoothstep(0.0075, 0.0105, rec - filo_)) * (1.0 - s_ * s_); }
		ALBEDO *= 1.0 - 0.34 * su_ * humedo * suelta;      // riendo, el de arriba queda en la sombra del bigote
		ALBEDO *= mix(1.0, mix(0.80, 0.78, wr), smoothstep(0.0205, 0.0265, abs(lab.x + 0.0030)) * humedo);
	} }
	if (hay_cara > 0.5 && lab.z > 0.12 && abs(lab.y - 1.7485) < 0.020) {      // por dentro, riendo (calcado de su foto): el forro es granate oscuro, no negro; el borde del labio conserva su color y se apaga hacia dentro
		float lx_ = abs(lab.x + 0.0025), ab_ = smoothstep(0.30, 0.80, pomulo) * COLOR.a * smoothstep(0.020, 0.016, abs(lab.y - 1.7485));
		float rin = lab.w * smoothstep(0.0190, 0.0215, lx_) * smoothstep(-3.6, -2.2, _junta(lab.xyz)) * smoothstep(0.0300, 0.0275, lx_);
		vec3 hondo = mix(vec3(0.110, 0.036, 0.036), vec3(0.070, 0.020, 0.021), smoothstep(0.010, 0.022, lx_));
		vec3 lab_c = mix(vec3(0.200, 0.074, 0.080), vec3(0.480, 0.266, 0.276), lab.w) * mix(1.0, mix(0.55, 1.0, smoothstep(0.02, 0.60, COLOR.r)), lab.w) * mix(1.0, 0.85, smoothstep(0.012, 0.024, lx_));
		float lu_ = clamp(dot(textureGrad(labio, luv, ldx, ldy).rgb, vec3(0.4)) / max(dot(textureLod(labio, luv, 5.0).rgb, vec3(0.4)), 0.01), 0.55, 1.4);
		une_ = ab_ * max(smoothstep(1.0, 0.985, COLOR.r), lab.w * humedo * (1.0 - smoothstep(0.0042, 0.0092, bj_)));      // de dentro a fuera sin canto: el cambio se reparte en varios milímetros y los surcos siguen
		lab_c *= mix(1.0, lu_, lab.w * smoothstep(0.35, 0.95, COLOR.r));
		ALBEDO = mix(ALBEDO, lab_c, mix(smoothstep(0.999, 0.975, COLOR.r) * ab_, une_, lab.w)); NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(0.0, 0.25, 0.0, 0.0)).xyz + VIEW), 0.92 * lab.w * une_ * smoothstep(0.0215, 0.0165, lx_)));      // mira hacia dentro, pero la carne mojada recoge la luz de delante
		float ab2_ = max(smoothstep(0.30, 0.80, pomulo), suelta) * COLOR.a * smoothstep(0.020, 0.016, abs(lab.y - 1.7485));      // el forro de las comisuras también queda oscuro con la boca abierta sin sonreír
		ALBEDO = mix(ALBEDO, hondo, max(ab_ * max(mix(smoothstep(0.46, 0.24, COLOR.r), smoothstep(0.12, 0.03, COLOR.r), lab.w), rin), ab2_ * forro * smoothstep(0.014, 0.018, lx_)));
		float esc_ = ab_ * lab.w * smoothstep(1.7486, 1.7493, lab.y) * smoothstep(0.013, 0.016, lx_); ALBEDO = mix(ALBEDO, vec3(0.040, 0.012, 0.013), esc_);      // piel doblada dentro de la comisura: es fondo, no labio
		float bajo_ = puesta.z - _cara_dientes(puesta.x); ALBEDO *= mix(vec3(1.0), vec3(0.42, 0.26, 0.27), ab_ * lab.w * smoothstep(1.0, 0.98, COLOR.r) * smoothstep(0.0012, -0.0004, bajo_));      // sombra fina que dejan los dientes en el labio
	}
	float hun = 0.0; vec2 pen = vec2(0.0);
	if (hay_cara > 0.5 && COLOR.a > 0.01) {
		vec2 te = vec2(1.0 / 1024.0, 0.0);
		vec3 c0 = texture(arrugas, UV2).rgb - 0.50196;
		hun = dot(c0, arruga) * COLOR.a;
		pen = vec2(dot(texture(arrugas, UV2 + te.xy).rgb - texture(arrugas, UV2 - te.xy).rgb, arruga), dot(texture(arrugas, UV2 + te.yx).rgb - texture(arrugas, UV2 - te.yx).rgb, arruga)) * COLOR.a;
		ALBEDO *= exp(hun * vec3(0.9, 1.05, 1.1));      // el fondo del pliegue es más oscuro y rojizo
	}
	if (sucio > 0.001) {
		float man = clamp((ruido(UV * 40.0) * 0.6 + ruido(UV * 112.0 + 7.3) * 0.4 - 0.5) * 2.2 + 0.5, 0.0, 1.0);
		ALBEDO = mix(ALBEDO, polvo * 0.85, smoothstep(0.7 - 0.4 * sucio, 1.3 - 0.4 * sucio, man) * (0.2 + 0.35 * sucio));
	}
	// a pleno sol la piel no llega a blanco: más densa en la luz, con el mismo color
	{ float lz = dot(ALBEDO, vec3(0.30, 0.59, 0.11)); ALBEDO = mix(vec3(lz), ALBEDO, 1.04) * mix(0.93, 0.78, smoothstep(0.12, 0.50, lz)); }
	NORMAL_MAP = mix(texture(mapa_n, UV).rgb, mix(vec3(0.5, 0.5, 1.0), texture(rostro_n, UV2).rgb, 0.85), COLOR.a);
	NORMAL_MAP.xy = mix(NORMAL_MAP.xy, vec2(0.5), 0.65 * dentro);
	if (hay_cara > 0.5 && lab.z > 0.12 && abs(lab.y - 1.7485) < 0.020) { NORMAL_MAP.xy = mix(NORMAL_MAP.xy, vec2(0.5), 0.70 * lab.w * une_ * smoothstep(0.98, 0.50, COLOR.r)); hueco_ = max(smoothstep(0.30, 0.80, pomulo) * COLOR.a * lab.w * smoothstep(1.7486, 1.7493, lab.y) * smoothstep(0.013, 0.016, abs(lab.x + 0.0025)), COLOR.a * smoothstep(0.30, 0.80, pomulo) * smoothstep(0.80, 0.45, COLOR.r) * smoothstep(0.015, 0.020, abs(lab.x + 0.0025))); }
	if (humedo > 0.001) { NORMAL_MAP = mix(NORMAL_MAP, textureGrad(labio_n, luv, ldx, ldy).rgb, humedo); }
	NORMAL_MAP.xy += vec2(-pen.x, pen.y) * 1.6;
	NORMAL_MAP_DEPTH = 1.0;
	AO = mix(max(m.r, 0.75), mix(0.25, 1.0, texture(rostro_ao, UV2).r), COLOR.a);      // bajo la manga la oclusión pintada es casi negra: al subir la manga se veía una mancha
	AO = mix(AO, 1.0, dentro); AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = clamp(mix(m.g, max(m.g, 0.66), COLOR.a), 0.42, 1.0);
	SPECULAR = 0.35 * mix(1.0, COLOR.r, COLOR.a);      // en la cara COLOR.r es la sombra entre los labios
	ROUGHNESS = mix(ROUGHNESS, mix(mix(0.62, 0.47, lab.w), 0.44, smoothstep(0.30, 0.80, pomulo)), humedo); SPECULAR = mix(SPECULAR, mix(mix(0.30, 0.46, lab.w), 0.48, smoothstep(0.30, 0.80, pomulo)), humedo);      // el de abajo, algo húmedo, como en sus fotos grasa_l = 1.0 - humedo;
	ROUGHNESS = mix(ROUGHNESS, 0.30, 0.8 * panza); SPECULAR = mix(SPECULAR, 0.70, panza);
	ROUGHNESS = mix(ROUGHNESS, 0.72, humedo); SPECULAR = mix(SPECULAR, 0.22, humedo);
	if (humedo * lab.w * pomulo > 0.01) { float bj = bj_, xm = puesta.x * 1000.0 + 1.5;      // la luz de delante se rompe en los surcos del labio
		float lu = dot(textureGrad(labio, luv, ldx, ldy).rgb, vec3(0.4)) / max(dot(textureLod(labio, luv, 5.0).rgb, vec3(0.4)), 0.01);
		float gr = xm + 0.35 * sin(bj * 1400.0 + xm * 1.3), tira = 0.86 + 0.16 * sin(gr * 3.3 + 2.4 * sin(xm * 0.9)) + 0.10 * sin(gr * 7.9 + 1.0), fino = 0.5 + 0.5 * sin(bj * 9000.0 + 1.6 * sin(xm * 1.9));
		agua = humedo * lab.w * smoothstep(0.30, 0.80, pomulo) * smoothstep(0.0022, 0.0040, bj) * smoothstep(0.0090, 0.0058, bj + 0.0006 * sin(xm * 2.3)) * smoothstep(12.5, 4.5, abs(xm)) * smoothstep(0.55, 1.35, tira * lu * lu) * mix(1.0, 0.45 + 0.55 * fino, smoothstep(0.0042, 0.0070, bj)); }      // brillo húmedo en la panza del labio
	if (poro > 0.0 && COLOR.a < 0.99 && lab.y > 1.74) {	// pelo rapado: el degradado pintado es una mancha gris lisa; de cerca son pelitos sueltos sobre la piel
		vec3 t = texture(color, UV).rgb;
		float gris = max(1.0 - smoothstep(0.05, 0.20, dot(t, vec3(0.3, 0.6, 0.1))), 1.0 - COLOR.r);      // el degradado va en el color de los vértices (COLOR.r) y, arriba, pintado (la piel limpia no baja de 0,21)
		float wr = poro * (1.0 - COLOR.a) * smoothstep(1.74, 1.77, lab.y) * smoothstep(0.06, 0.30, gris) * (1.0 - smoothstep(0.90, 1.0, gris));
		float um = min(texture(poros, UV * poro_k.z).a, texture(poros, UV.yx * poro_k.z * 1.31 + 0.41).a);
		float st = smoothstep(um - 0.10, um + 0.10, gris * 1.05);
		ALBEDO *= mix(1.0, mix(1.0 + 0.55 * gris * (1.0 - 0.7 * gris), 0.34, st), wr);
		ALBEDO = mix(ALBEDO, ALBEDO * vec3(1.10, 0.97, 0.90), wr * (1.0 - st) * gris);      // entre pelito y pelito se ve la piel, más cálida
	}
	{	// microrrelieve: sin él la piel es una superficie lisa que refleja como plastilina
		vec2 r2 = vec2(0.731, 0.682);
		vec3 pc = mix(texture(poros, UV * poro_k.x).rgb, texture(poros, UV2 * poro_k.y).rgb, COLOR.a);
		vec3 pg = mix(texture(poros, vec2(UV.x * r2.x - UV.y * r2.y, UV.x * r2.y + UV.y * r2.x) * poro_k.x * 0.37).rgb, texture(poros, vec2(UV2.x * r2.x - UV2.y * r2.y, UV2.x * r2.y + UV2.y * r2.x) * poro_k.y * 0.37).rgb, COLOR.a);
		float w = poro * (1.0 - humedo) * (1.0 - dentro) * (1.0 - hueco_);
		NORMAL_MAP.xy += ((pc.xy - 0.5) * 0.50 + (pg.xy - 0.5) * 0.30) * w;
		hoyo = w * clamp(1.0 - (0.7 * pc.b + 0.3 * pg.b), 0.0, 1.0);
		ALBEDO *= mix(vec3(1.0), vec3(0.76, 0.62, 0.59), 0.62 * hoyo);      // el fondo del poro es más oscuro y rojizo
		ROUGHNESS = clamp(ROUGHNESS - 0.10 * w + 0.45 * hoyo, 0.34, 1.0);      // la piel entre poros brilla algo más; el poro, nada
	}
	fina = m.b * mix(1.0, 0.30, COLOR.a);
	SPECULAR *= 1.0 - hueco_;      // en el fondo de la comisura no hay brillo
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	vec3 env = vec3(0.150, 0.088, 0.070);      // paso de luz a sombra cálido, sin cerco rojo
	vec3 d = clamp((vec3(nl) + env) / (1.0 + env), 0.0, 1.0);
	d = mix(d, d * d * (3.0 - 2.0 * d), 0.35);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += vec3(0.26, 0.10, 0.055) * fina * pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 2.0) * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0), nv = clamp(dot(NORMAL, VIEW), 0.05, 1.0), vh = clamp(dot(VIEW, h), 0.0, 1.0);
	float l = clamp(nl, 0.0, 1.0);
	float a = ROUGHNESS * ROUGHNESS, a2 = a * a, b2 = a2 * 0.2;
	float k = nh * nh * (a2 - 1.0) + 1.0, j = nh * nh * (b2 - 1.0) + 1.0;
	float D = mix(a2 / (PI * k * k), b2 / (PI * j * j), 0.15);      // dos lóbulos: mate ancho y brillo fino de grasa
	float F = 0.028 + 0.972 * pow(1.0 - vh, 5.0);
	SPECULAR_LIGHT += 0.30 * agua * smoothstep(0.35, 0.95, dot(normalize(LIGHT + VIEW), NORMAL)) * vec3(1.0, 0.97, 0.96) * ATTENUATION * LIGHT_COLOR / PI;
	{ float g2 = 0.024, q = nh * nh * (g2 - 1.0) + 1.0;      // capa de grasa: más lisa que la piel de debajo
	SPECULAR_LIGHT += vec3(0.95, 0.98, 1.0) * 0.45 * grasa * (0.35 + 0.65 * smoothstep(0.35, 0.65, 1.0 - ROUGHNESS)) * g2 / (PI * q * q) * F * l / (4.0 * mix(l, 1.0, 0.3) * mix(nv, 1.0, 0.3)) * ATTENUATION * LIGHT_COLOR; }
	SPECULAR_LIGHT += 0.42 * vec3(D * F * l / (4.0 * mix(l, 1.0, a * 0.5) * mix(nv, 1.0, a * 0.5) + 0.001)) * ATTENUATION * LIGHT_COLOR;
	SPECULAR_LIGHT *= mix(1.0, smoothstep(0.02, 0.12, dot(ALBEDO, vec3(0.3, 0.6, 0.1))), cuero) * (1.0 - 0.75 * hoyo);
}
