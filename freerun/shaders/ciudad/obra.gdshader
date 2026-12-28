shader_type spatial;
#include "res://shaders/grietas.gdshaderinc"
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
	c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))), gris) * tinte * COLOR.rgb;
	c *= 0.78 + 0.44 * r1;
	float rough = clamp(n.z, 0.45, 1.0) * rugo;
	vec2 nn = n.xy * 2.0 - 1.0;
	if (gira > 0.5) { nn = nn.yx; }
	if (descon > 0.0) {
		float m = r1 * 0.55 + r2 * 0.35 + r3 * 0.12 + (1.0 - smoothstep(0.0, 1.8, wp.y)) * 0.10;
		float p = smoothstep(1.0 - descon, 1.03 - descon, m);
		float borde = smoothstep(0.955 - descon, 1.0 - descon, m) * (1.0 - p);
		vec3 cb = texture(tb, q * 0.45).rgb;
		c = mix(c * (1.0 - 0.35 * borde), cb * vec3(0.62, 0.50, 0.42), p);
	}
	if (a.y < 0.5) {
		float ch = textureLod(ruido, vec2(q.x * 0.33, q.y * 0.045), 1.0).g;      // churretes
		c *= 1.0 - 0.30 * smoothstep(0.50, 0.86, ch) * smoothstep(0.35, 0.65, r2);
		c *= mix(0.55, 1.0, smoothstep(-0.1, 1.1 + r2, wp.y));                   // zócalo sucio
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
	vec3 N = normalize(wn + (T * nn.x + B * nn.y) * bump);
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = mix(0.28, 0.6, ch2);
}
