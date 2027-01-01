shader_type spatial;
#include "res://shaders/grietas.gdshaderinc"
render_mode ambient_light_disabled;
// Material de obra de la muestra: textura escaneada + revoco desconchado + suciedad + musgo + tono por pieza.
// La luz del cielo y los rebotes van horneados en COLOR (raíz de v/4); el sol y las sombras son en tiempo real.
uniform sampler2D ta : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D na : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nb : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 tinte = vec3(1.0);
uniform float gris = 0.0;            // cuánto color propio pierde la textura antes de teñirla
uniform float capa = 0.0;            // 1: lleva revoco (K.r)
uniform float vari = 0.3;            // diferencia de tono entre piezas
uniform float bump = 1.0;
uniform float suave = 0.0;           // rebaja el contraste de la foto
uniform float cielo_e = 2.5;
uniform float agua_y = -999.0;
uniform float verde = 0.0;           // cuánta hierba y musgo se ha comido la piedra
uniform float fijo = 0.0;            // 1: piedra que se mueve; el dibujo va pegado a su sitio de origen
uniform float grieta = 0.0;          // 0 sana, 1 a punto de partirse
varying vec4 K;
varying vec3 wp;
varying vec3 wn;
void vertex() { K = vec4(fract(UV2.x) / 0.98, UV2.y, floor(UV2.x) / 31.0, COLOR.a); wp = fijo > 0.5 ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; }
void fragment() {
	vec3 c = texture(ta, UV).rgb;
	vec3 n = texture(na, UV).xyz;
	float lum = c.g;
	if (suave > 0.0) { c = mix(c, textureLod(ta, UV, 8.0).rgb, suave); }
	c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))), gris) * tinte;
	vec2 q = abs(wn.y) > 0.6 ? wp.xz : vec2(wp.x + wp.z, wp.y);
	float r1 = texture(ruido, q * 0.11).r;
	float r2 = texture(ruido, q * 0.53 + 0.3).g;
	float r3 = texture(ruido, q * 1.9).b;
	c *= 1.0 + (K.b - 0.5) * vari * (1.0 - capa) + (r1 - 0.5) * 0.45;
	c = mix(c, c * vec3(1.03, 0.94, 0.83), smoothstep(0.45, 0.75, r2) * 0.5);
	float rough = n.z;
	vec2 nn = n.xy;
	if (capa > 0.5) {
		float m = K.r + (r1 - 0.5) * 0.9 + (r2 - 0.5) * 0.5 + (r3 - 0.5) * 0.18 - (0.5 - lum) * 0.35;
		float p = smoothstep(0.47, 0.5, m);
		float canto = smoothstep(0.40, 0.475, m) * (1.0 - p);
		vec3 cb = texture(tb, UV * 0.8 + 0.37).rgb;
		vec3 mb = texture(nb, UV * 0.8 + 0.37).xyz;
		cb = mix(cb, vec3(dot(cb, vec3(0.33))), 0.55) * (K.b < 0.3 ? vec3(1.55, 1.36, 1.08) : (K.b < 0.5 ? vec3(1.5, 1.12, 0.66) : (K.b < 0.7 ? vec3(1.42, 0.9, 0.66) : vec3(1.4, 1.22, 0.92)))) * (0.88 + 0.26 * r2);
		c = mix(c * (1.0 - canto * 0.45), cb, p);
		nn = mix(nn, mix(vec2(0.5), mb.xy, 0.55), p);
		rough = mix(rough, 0.9, p);
	}
	if (grieta > 0.01) {
		float g1 = abs(texture(ruido, q * 0.13 + 0.17 + (vec2(r2, r1) - 0.5) * 0.03).g - 0.5);
		float g2 = abs(texture(ruido, q * 0.31 + 0.61).r - 0.5);
		float w1 = 0.0075 * grieta * smoothstep(0.35, 0.8, r1 + grieta * 0.4) ;
		float gr = max(1.0 - smoothstep(w1 * 0.45, w1, g1), (1.0 - smoothstep(w1 * 0.25, w1 * 0.6, g2)) * 0.8);
		vec2 dq = fwidth(q);                 // en los cantos la proyección salta: ahí no hay grieta
		c *= 1.0 - 0.8 * gr * (1.0 - smoothstep(0.04, 0.2, max(dq.x, dq.y)));
	}
	vec2 gt = grietas(wp, wn, length(VERTEX));
	c = mix(c, c * 1.3 + vec3(0.02), gt.y * 0.4);
	c *= 1.0 - 0.8 * gt.x;
	// churretes y polvo
	float suc = K.g * (0.2 + 0.75 * r2);
	if (abs(wn.y) < 0.5) { suc += smoothstep(0.55, 0.8, textureLod(ruido, vec2((wp.x + wp.z) * 0.9, wp.y * 0.07), 2.0).g) * 0.2; }
	c = mix(c, c * vec3(0.46, 0.39, 0.31), clamp(suc, 0.0, 0.85));
	float mus = smoothstep(0.38, 0.62, K.a + (r3 - 0.5) * 0.45 + (r2 - 0.5) * 0.5 + clamp(wn.y, 0.0, 1.0) * 0.06);
	c = mix(c, vec3(0.115, 0.15, 0.035) * (0.55 + 1.1 * r3), mus * 0.82);
	rough = mix(rough, 1.0, mus);
	if (verde > 0.0) {
		float v = r1 * 0.55 + r2 * 0.30 + (r3 - 0.5) * 0.22 + clamp(wn.y, 0.0, 1.0) * 0.20 + (verde - 0.5) * 0.42;
		if (verde > 0.95) {                  // el suelo: a claros, con tierra y hierba seca
			float g1 = texture(ruido, wp.xz * 0.023 + 0.41).g;
			v -= 0.30 * smoothstep(0.42, 0.62, g1) + 0.10;
			c *= 1.25;
		}
		v = smoothstep(0.50, 0.68, v);
		vec3 h = mix(vec3(0.125, 0.180, 0.040), vec3(0.290, 0.320, 0.100), r3 * 0.6 + r2 * 0.4);
		h = mix(h, vec3(0.40, 0.35, 0.17), smoothstep(0.50, 0.75, texture(ruido, q * 0.047 + 0.2).b) * 0.55);
		c = mix(c, h * (0.45 + 1.3 * lum), v * 0.88);
	}
	float moj = 1.0 - smoothstep(agua_y + 0.05, agua_y + 0.5 + r2 * 0.3, wp.y);
	c *= mix(vec3(1.0), vec3(0.42, 0.45, 0.42), moj);
	rough = mix(rough, 0.25, moj * 0.8);
	vec3 luz = COLOR.rgb * COLOR.rgb * 4.0 * cielo_e * vec3(0.95, 1.0, 1.1) + vec3(0.055, 0.055, 0.066);
	if (wp.y < agua_y + 0.02) {
		float a = texture(ruido, wp.xz * 0.21 + TIME * vec2(0.02, 0.013)).b;
		float b = texture(ruido, wp.xz * 0.24 - TIME * vec2(0.017, 0.02)).b;
		luz += vec3(0.9, 1.0, 0.85) * pow(1.0 - abs(a - b), 14.0) * 0.35;
	}
	NORMAL_MAP = vec3(nn, 1.0);
	NORMAL_MAP_DEPTH = bump;
	ALBEDO = c;
	EMISSION = c * luz * (0.78 + 0.44 * clamp(nn.y, 0.0, 1.0));
	ROUGHNESS = clamp(rough, 0.2, 1.0);
	SPECULAR = 0.25;
}
