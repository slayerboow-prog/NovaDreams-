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
uniform float lejos = 0.0;          // 1: a lo lejos se pintan las ventanas (el detalle de verdad ya no está cargado)
uniform float dibujo = 0.0;         // 1: esgrafiado de dos tonos, 2: mosaico hidráulico
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec3 a = abs(wn);
	vec3 T; vec3 B; vec2 q;
	if (a.y > 0.62) { q = wp.xz; T = vec3(1.0, 0.0, 0.0); B = vec3(0.0, 0.0, -1.0); }
	else if (a.x > a.z) { q = vec2(wp.z, -wp.y); T = vec3(0.0, 0.0, 1.0); B = vec3(0.0, 1.0, 0.0); }
	else { q = vec2(wp.x, -wp.y); T = vec3(1.0, 0.0, 0.0); B = vec3(0.0, 1.0, 0.0); }
	vec2 uv = q * escala;
	if (gira > 0.5) { uv = uv.yx; }
	vec3 c = texture(ta, uv).rgb;
	c = mix(c, textureLod(ta, uv, 7.0).rgb, suave);
	vec3 n = texture(na, uv).xyz;
	float r1 = texture(ruido, q * 0.045).r;
	float r2 = texture(ruido, q * 0.21 + 0.3).g;
	float r3 = texture(ruido, q * 0.9).b;
	c /= media; c = mix(vec3(1.0), c, contraste);
	float fino = dot(texture(ta, uv * 4.3 + 0.37).rgb / media, vec3(0.333)); c *= mix(1.0, clamp(0.55 + 0.45 * fino, 0.6, 1.35), (1.0 - smoothstep(4.0, 16.0, length(VERTEX))) * (1.0 - suave) * 0.8);
	c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))), gris) * tinte * pow(COLOR.rgb, vec3(1.45));
	c *= 0.74 + 0.50 * r1;
	float rough = clamp(n.z, 0.45, 1.0) * rugo;
	vec2 nn = n.xy * 2.0 - 1.0;
	if (gira > 0.5) { nn = nn.yx; }
	if (descon > 0.0) {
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
	}
	if (lejos > 0.5 && a.y < 0.5) {
		float dl = max(siempre, smoothstep(95.0, 125.0, length(VERTEX)));
		vec2 f = fract(vec2(q.x / 2.7, wp.y / 3.2)) - 0.5;
		float w = step(abs(f.x), 0.17) * step(abs(f.y), 0.30);
		c = mix(c, vec3(0.07, 0.10, 0.12), w * dl * 0.85);
		c = mix(c, c * 0.72, step(0.46, abs(f.y)) * dl * 0.6);
	}
	if (a.y < 0.5) {
		float ch = textureLod(ruido, vec2(q.x * 0.33, q.y * 0.045), 1.0).g;      // churretes
		c *= 1.0 - 0.30 * smoothstep(0.50, 0.86, ch) * smoothstep(0.35, 0.65, r2);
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
			float f = fract((wp.y - (COLOR.a * 24.0 - 12.0)) / 3.2);
			ao *= mix(0.50, 1.0, smoothstep(0.0, 0.16, 1.0 - f)) * mix(0.72, 1.0, smoothstep(0.0, 0.05, f));
		}
		float hs = wp.y - suelo_en(wp.xz + wn.xz * 0.9);
		ao *= mix(0.38, 1.0, smoothstep(-0.1, 1.3 + r2, hs));
		c *= mix(vec3(0.62, 0.60, 0.52), vec3(1.0), smoothstep(0.2, 1.1 + r1 * 1.2, hs));      // humedad del zócalo
	}
	float cv = a.y < 0.5 ? cielo_pared(wp, wn) : (wn.y > 0.5 ? cielo_suelo(wp) : 0.55);
	if (a.y < 0.5 && metal < 0.3) { c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.86); }      // ocres apagados, no pintura nueva
	c *= mix(1.0, ao, 0.55);
	AO = clamp(ao * cv, 0.0, 1.0); AO_LIGHT_AFFECT = 0.22;
	vec3 N = normalize(wn + (T * nn.x + B * nn.y) * bump);
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	ALBEDO = c;
	vec3 li = farolas(wp, wn); vec3 em = c * li * (0.55 + 0.45 * clamp(dot(N, normalize(vec3(wn.x, 0.55, wn.z))), 0.0, 1.0) * 1.3) + c * vec3(1.0, 0.72, 0.46) * propia * (0.35 + 1.6 / (1.0 + 0.55 * dot(fract(wp.xz / 4.2) - 0.5, fract(wp.xz / 4.2) - 0.5) * 17.6));
	if (lejos > 0.5 && a.y < 0.5) {         // ventanas encendidas de los edificios lejanos
		float dl = max(siempre, smoothstep(95.0, 125.0, length(VERTEX))); vec2 g = vec2(q.x / 2.7, wp.y / 3.2); vec2 f = fract(g) - 0.5;
		float az = fract(sin(dot(floor(g), vec2(12.98, 78.2))) * 43758.5); em += vec3(1.0, 0.62, 0.30) * step(abs(f.x), 0.17) * step(abs(f.y), 0.30) * step(0.62, az) * dl * 0.8 * smoothstep(0.2, 1.0, encendido);
	}
	EMISSION = em;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = mix(0.28, 0.6, ch2);
}
