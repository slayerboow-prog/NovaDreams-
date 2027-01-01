shader_type spatial;
#include "res://shaders/grietas.gdshaderinc"
#include "luces.gdshaderinc"
// Obra del casco antiguo: textura escaneada con relieve, proyectada en el mundo; suciedad que chorrea,
// zócalo húmedo, charcos en el suelo y tono propio por casa.
uniform sampler2D ta : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D na : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tb : source_color, filter_linear_mipmap, repeat_enable;   // lo que asoma donde falta el revoco
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 tinte = vec3(1.0);
uniform float gris = 0.3;
uniform float escala = 0.4;          // repeticiones por metro
uniform float bump = 1.0;
uniform float descon = 0.0;          // cuánto revoco se ha caído
uniform float mojado = 0.0;          // charcos (solo mirando hacia arriba)
uniform float rugo = 1.0;
uniform float metal = 0.0;
uniform float suave = 0.0;           // rebaja las grietas de la foto
uniform float gira = 0.0;            // 1: la veta va en vertical
uniform vec3 media = vec3(0.2);       // color medio de la foto: la textura solo aporta variación y el color lo pone la casa
uniform float contraste = 1.0;
uniform float propia = 0.0;          // luz propia (interiores encendidos)
uniform float siempre = 0.0;        // edificios de fondo: ventanas pintadas también de cerca
uniform float costa = 0.0;          // fachadas lejanas de apartamento de playa: puerta corredera ancha y terraza de antepecho blanco
uniform float limpio = 0.0;         // pueblo encalado junto al mar: sin verdín en el zócalo y con pocos churretes
uniform float lejos = 0.0;          // 1: a lo lejos se pintan las ventanas (el detalle de verdad ya no está cargado)
uniform float dibujo = 0.0;
uniform float tope = 0.37;                    // claridad máxima de una fachada al sol (los paneles blancos de un museo moderno la suben)
uniform vec2 lejos_d = vec2(95.0, 125.0);      // a qué distancia empiezan las ventanas pintadas (donde deja de dibujarse el detalle de verdad)         // 1: esgrafiado de dos tonos, 2: mosaico hidráulico
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec3 a = abs(wn);
	// una sola lectura del suelo de la calle para todo lo que la necesita (zócalo, farolas y sombra)
	vec2 qm = en_mapa(wp.xz + wn.xz * 0.9); float hm = wp.y - (textureLod(m_alto, qm, 0.0).r * cota.y + cota.x); bool enm = qm.x > 0.004 && qm.y > 0.004 && qm.x < 0.996 && qm.y < 0.996;
	vec2 so = vec2(1.0); if (sol_fijo > 0.5 && enm) { so = sol_q(qm, hm); }
	vec3 T; vec3 B; vec2 q;
	if (a.y > 0.62) { q = wp.xz; T = vec3(1.0, 0.0, 0.0); B = vec3(0.0, 0.0, -1.0); }
	else if (a.x > a.z) { q = vec2(wp.z, -wp.y); T = vec3(0.0, 0.0, 1.0); B = vec3(0.0, 1.0, 0.0); }
	else { q = vec2(wp.x, -wp.y); T = vec3(1.0, 0.0, 0.0); B = vec3(0.0, 1.0, 0.0); }
	vec2 uv = q * escala;
	if (gira > 0.5) { uv = uv.yx; }
	vec3 c = texture(ta, uv).rgb;
	if (suave > 0.0) { c = mix(c, textureLod(ta, uv, 7.0).rgb, suave); }
	vec3 n = texture(na, uv).xyz;
	float r1 = texture(ruido, q * 0.045).r;
	float r2 = texture(ruido, q * 0.21 + 0.3).g;
	c /= media; c = mix(vec3(1.0), c, contraste);
	if (movil < 0.5) { float fino = dot(texture(ta, uv * 4.3 + 0.37).rgb / media, vec3(0.333)); c *= mix(1.0, clamp(0.55 + 0.45 * fino, 0.6, 1.35), (1.0 - smoothstep(4.0, 16.0, length(VERTEX))) * (1.0 - suave) * 0.8); }
	c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))), gris) * tinte * pow(COLOR.rgb, vec3(1.45));
	c *= 0.74 + 0.50 * r1;
	float rough = clamp(n.z, 0.45, 1.0) * rugo;
	vec2 nn = n.xy * 2.0 - 1.0;
	if (gira > 0.5) { nn = nn.yx; }
	if (descon > 0.0) {
		float r3 = texture(ruido, q * 0.9).b;
		float m = r1 * 0.55 + r2 * 0.35 + r3 * 0.12;
		float p = smoothstep(1.0 - descon, 1.03 - descon, m);
		float borde = smoothstep(0.955 - descon, 1.0 - descon, m) * (1.0 - p);
		vec3 cb = texture(tb, q * 0.45).rgb * 1.5;
		c = mix(c * (1.0 - 0.35 * borde), cb * vec3(0.62, 0.50, 0.42), p);
	}
	if (dibujo > 0.5 && dibujo < 1.5 && a.y < 0.5) {       // esgrafiado: óvalos y tallos en cenefa
		vec2 g = vec2(q.x / 0.92, wp.y / 1.07);
		vec2 f = fract(g) - 0.5;
		float o = abs(length(f * vec2(1.0, 0.82)) - 0.36);
		float t = abs(f.x - 0.13 * sin(f.y * 12.566));
		float fl = length(f) - 0.085 * (1.0 + 0.35 * cos(atan(f.y, f.x) * 6.0));
		float m = max(max(1.0 - smoothstep(0.022, 0.034, o), 1.0 - smoothstep(0.018, 0.03, t)), 1.0 - smoothstep(0.0, 0.015, fl));
		c = mix(c, c * vec3(0.70, 0.56, 0.48), m * 0.62 * (1.0 - smoothstep(35.0, 70.0, length(VERTEX))));
	}
	if (dibujo > 2.5 && a.y < 0.5) {                        // estuco que imita sillares: juntas finas y un tono por pieza
		vec2 g = vec2(q.x / 0.95, wp.y / 0.42); g.x += 0.5 * mod(floor(g.y), 2.0); vec2 f = abs(fract(g) - 0.5); float ce = 1.0 - smoothstep(22.0, 55.0, length(VERTEX));
		float jt = max(smoothstep(0.482, 0.494, f.x), smoothstep(0.455, 0.485, f.y)); c *= 0.95 + 0.10 * fract(sin(dot(floor(g), vec2(12.9, 78.2))) * 4375.5); c *= 1.0 - 0.38 * jt * ce;
	}
	if (dibujo > 1.5 && dibujo < 2.5) {                                     // mosaico hidráulico
		vec2 g = wp.xz / 0.40; vec2 f = fract(g) - 0.5; vec2 h = abs(f);
		float e = step(h.x + h.y, 0.32); float r = step(length(f), 0.14); float b = step(0.47, max(h.x, h.y)); float es = step(0.78, h.x + h.y);
		c = mix(vec3(0.80, 0.74, 0.62), vec3(0.42, 0.16, 0.12), e); c = mix(c, vec3(0.86, 0.78, 0.55), r); c = mix(c, vec3(0.16, 0.28, 0.34), es); c = mix(c, c * 0.6, b) * (0.8 + 0.4 * r2);
		c = mix(c, vec3(0.50, 0.40, 0.33), smoothstep(0.25, 0.9, fwidth(g.x) + fwidth(g.y))) * 0.42;      // de lejos el dibujo no cabe en un píxel: su color medio, no puntos; y está bajo techo
	}
	if (lejos > 0.5 && a.y < 0.5) {         // fachada pintada de los edificios lejanos: hueco con marco, cristal que refleja el cielo, persiana a medio bajar, balcón de hierro e imposta
		float dl = max(siempre, smoothstep(lejos_d.x, lejos_d.y, length(VERTEX)));
		vec2 g = vec2(q.x / 2.7, wp.y / 3.2); vec2 f = fract(g) - 0.5; vec2 id = floor(g); float px = clamp(0.55 * max(fwidth(g.x), fwidth(g.y)), 0.001, 0.2);
		float h1 = fract(sin(dot(id, vec2(12.98, 78.2))) * 43758.5); float h2 = fract(h1 * 17.31 + 0.3); float h3 = fract(h1 * 5.77 + 0.7);
		float mw = mix(0.17, 0.31, costa); float w = (1.0 - smoothstep(mw - px, mw + px, abs(f.x))) * (1.0 - smoothstep(0.30 - px, 0.30 + px, abs(f.y)));
		float marco = (1.0 - smoothstep(mw + 0.045 - px, mw + 0.045 + px, abs(f.x))) * (1.0 - smoothstep(0.345 - px, 0.345 + px, abs(f.y + 0.005))) * (1.0 - w);
		vec3 cristal = mix(vec3(0.045, 0.060, 0.075), vec3(0.30, 0.40, 0.50), 0.30 + 0.35 * smoothstep(-0.3, 0.3, f.y)) * (0.75 + 0.5 * h2);
		cristal = mix(cristal, c * 0.45, (1.0 - smoothstep(0.004, 0.010 + px, min(abs(f.x), abs(f.y - 0.06)))) * 0.8);      // parteluz y travesaño
		float baja = mix(0.10, 0.62, h2) * step(0.42, h1);                                                              // persiana: cuánto tapa desde arriba
		vec3 per = mix(mix(vec3(0.16, 0.30, 0.20), vec3(0.36, 0.24, 0.14), step(0.5, h3)), vec3(0.62, 0.56, 0.44), step(0.8, h3)) * (0.82 + 0.18 * step(0.5, fract(wp.y * 9.0)));
		cristal = mix(cristal, per, step(0.30 - baja * 0.6, f.y) * step(0.001, baja));
		c = mix(c, c * 1.10 + 0.02, marco * dl * 0.8);
		c = mix(c, cristal, w * dl);
		c *= 1.0 - 0.30 * dl * (1.0 - smoothstep(0.0, 0.06, -f.y - 0.345)) * step(f.y, -0.345) * (1.0 - smoothstep(0.215, 0.26, abs(f.x)));      // sombra bajo el alféizar
		float te5 = costa * dl * step(0.35, fract(sin(floor(g.x) * 7.13 + floor(wp.y / 60.0)) * 317.7)); c = mix(c, vec3(0.62, 0.60, 0.55) * (0.9 + 0.1 * r1), te5 * step(f.y, -0.14)); c *= 1.0 - 0.45 * te5 * smoothstep(0.40, 0.47, f.y);      // antepecho corrido y sombra bajo la losa de arriba
		float bal = (1.0 - costa) * step(0.45, h3) * (1.0 - smoothstep(0.26 - px, 0.26 + px, abs(f.x)));                                 // balcón: losa y barrotes
		c = mix(c, c * 0.55, bal * dl * (1.0 - smoothstep(0.012, 0.02 + px, abs(f.y + 0.325))));
		c = mix(c, vec3(0.05, 0.05, 0.055), bal * dl * step(-0.32, f.y) * step(f.y, -0.10) * (0.35 + 0.45 * step(0.6, fract(g.x * 34.0))) * (1.0 - smoothstep(0.02, 0.2, px)));
		c = mix(c, c * 0.72, step(0.46, abs(f.y)) * dl * 0.6);
	}
	if (a.y < 0.5) {
		float ch = textureLod(ruido, vec2(q.x * 0.33, q.y * 0.045), 1.0).g;      // churretes
		c *= 1.0 - mix(0.30, 0.10, limpio) * smoothstep(0.50, 0.86, ch) * smoothstep(0.35, 0.65, r2);
	}
	if (metal < 0.3) {
		vec2 gr = grietas(wp, wn, length(VERTEX));
		c = mix(c, c * 1.35 + vec3(0.02), gr.y * 0.45);
		c *= 1.0 - 0.72 * gr.x;
	}
	float ch2 = 0.0;
	if (mojado > 0.0 && wn.y > 0.8) {
		ch2 = smoothstep(0.56 - mojado * 0.12, 0.66 - mojado * 0.12, r1 * 0.7 + r2 * 0.3 + (0.5 - n.y) * 0.1);
		c *= mix(vec3(0.80), vec3(0.34, 0.36, 0.40), ch2);
		rough = mix(rough * 0.62, 0.07, ch2);
		nn *= 1.0 - 0.95 * ch2;
	}
	float ao = 1.0;
	if (a.y < 0.5) {
		if (COLOR.a < 0.98) {                       // sombra bajo cada cornisa y mugre que baja de los alféizares
			float f = fract((wp.y - (COLOR.a * cota.y + cota.x)) / 3.2);
			ao *= mix(0.50, 1.0, smoothstep(0.0, 0.16, 1.0 - f)) * mix(0.72, 1.0, smoothstep(0.0, 0.05, f));
		}
		float hs = hm;
		ao *= mix(mix(0.38, 0.74, limpio), 1.0, smoothstep(-0.1, mix(1.3 + r2, 0.5, limpio), hs));
		c *= mix(mix(vec3(0.62, 0.60, 0.52), vec3(0.88, 0.86, 0.82), limpio), vec3(1.0), smoothstep(0.0, mix(1.1 + r1 * 1.2, 0.35 + r1 * 0.4, limpio), hs));      // humedad del zócalo
	}
	float cv = sol_fijo > 0.5 ? mix(0.55, 1.0, so.y) : a.y < 0.5 ? cielo_pared(wp, wn) : (wn.y > 0.5 ? cielo_suelo(wp) : 0.55);
	if (a.y < 0.5 && metal < 0.3) { c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.86); }      // ocres apagados, no pintura nueva
	if (a.y < 0.5 && metal < 0.3) { float lu = dot(c, vec3(0.3, 0.6, 0.1)); c *= mix(1.0, tope / max(lu, tope), 0.75); }      // tope de claridad: un revoco blanco al sol no debe quemarse
	if (a.y > 0.5 && metal < 0.3) { float lu = dot(c, vec3(0.3, 0.6, 0.1)); c *= mix(1.0, 0.34 / max(lu, 0.34), 0.8); }      // y una azotea clara al sol, tampoco
	c *= mix(1.0, ao, 0.55);
	AO = clamp(ao * cv, 0.46, 1.0);      // en la sombra de una calle estrecha sigue entrando luz del cielo: nunca negro
	 AO_LIGHT_AFFECT = 0.22;
	vec3 N = normalize(wn + (T * nn.x + B * nn.y) * bump);
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	ALBEDO = c;
	vec3 li = enm ? farolas_q(qm, hm, wn) : vec3(0.0); vec3 em = c * li * (0.55 + 0.45 * clamp(dot(N, normalize(vec3(wn.x, 0.55, wn.z))), 0.0, 1.0) * 1.3);
	if (propia > 0.0) { em += c * vec3(1.0, 0.72, 0.46) * propia * (0.35 + 1.6 / (1.0 + 0.55 * dot(fract(wp.xz / 4.2) - 0.5, fract(wp.xz / 4.2) - 0.5) * 17.6)); }
	if (lejos > 0.5 && a.y < 0.5) {         // ventanas encendidas de los edificios lejanos
		float dl = max(siempre, smoothstep(lejos_d.x, lejos_d.y, length(VERTEX))); vec2 g = vec2(q.x / 2.7, wp.y / 3.2); vec2 f = fract(g) - 0.5;
		float az = fract(sin(dot(floor(g), vec2(12.98, 78.2))) * 43758.5); em += vec3(1.0, 0.62, 0.30) * step(abs(f.x), 0.17) * step(abs(f.y), 0.30) * step(0.62, az) * dl * 0.8 * smoothstep(0.2, 1.0, encendido);
	}
	v_sol = so.x;
	EMISSION = em;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = mix(0.28, 0.6, ch2);
	v_f0 = 0.16 * SPECULAR * SPECULAR;
}
