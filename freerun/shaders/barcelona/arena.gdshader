shader_type spatial;
#include "luces.gdshaderinc"
// Arena, tierra suelta y sal. El relieve de las huellas llega en una textura que rodea al atleta y se repite (BcnArena): 0.5 = liso, menos = hundido, más = el borde que se levanta.
uniform sampler2D ta : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D na : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D huellas : filter_linear, repeat_enable, hint_default_black;
uniform vec3 media = vec3(0.2);
uniform vec3 tinte = vec3(0.2);
uniform float escala = 0.4;
uniform float ondas = 1.0;            // rizos que hace el viento en la arena seca
uniform float ventana = 0.0;          // metros que abarca la textura de huellas; 0 = no hay
uniform vec3 centro = vec3(0.0);
uniform sampler2D m_color : source_color, filter_linear, repeat_disable, hint_default_white;
uniform float con_color = 0.0;      // color real de la foto aérea, metro a metro
uniform sampler2D m_orilla : filter_linear, repeat_disable, hint_default_white; uniform float con_orilla = 0.0;      // metros a la línea de agua (tools/barcelona/orilla.py)
// hasta dónde llega el agua en cada vaivén: se retira 1 m y sube otro tanto por la arena
float vaiven(vec2 p, float n) { return 0.75 * sin(TIME * 0.62 + n * 5.0) + 0.35 * sin(TIME * 0.37 + (p.x + p.y) * 0.06) - 0.1; }
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	float d = length(VERTEX); vec2 q = wp.xz; vec2 uv = q * escala;
	vec3 n = texture(na, uv).xyz * 2.0 - 1.0; vec3 t = texture(ta, uv).rgb / media; vec3 t2 = texture(ta, uv * 0.23 + 0.37).rgb / media;
	float n1 = texture(ruido, q * 0.043).r; float n2 = texture(ruido, q * 0.21).g;
	vec3 c = mix(t, t2, 0.45); c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 0.5) * tinte * pow(COLOR.rgb, vec3(1.45)) * (0.80 + 0.26 * n1 + 0.14 * n2);
	float s = con_orilla > 0.5 ? textureLod(m_orilla, en_todo(q), 0.0).r * 31.875 - 16.0 : -16.0;
	if (con_color > 0.5) { vec3 real = textureLod(m_color, en_todo(q), 0.0).rgb; if (s > -14.5) real = mix(real, vec3(0.55, 0.49, 0.40), max(smoothstep(-10.0, -5.0, s), smoothstep(-0.03, 0.01, real.g - real.r))); real *= mix(1.0, max(1.0, 0.46 / max(dot(real, vec3(0.3, 0.6, 0.1)), 0.2)), smoothstep(-15.9, -11.0, s));      // el día de la foto el mar llegaba a otro sitio
		 float lu = dot(c / max(tinte * pow(COLOR.rgb, vec3(1.45)), vec3(0.01)), vec3(0.3, 0.6, 0.1)); c = mix(min(lu, 1.4), 1.0, 0.86) * real * vec3(1.03, 1.0, 0.93) * 0.56 * (0.96 + 0.05 * n1 + 0.03 * n2); }
	float cerca = 1.0 - smoothstep(9.0, 26.0, d); vec2 g = n.xy * 0.55;
	float fa = (q.x * 0.83 + q.y * 0.56) * 46.0 + n2 * 9.0 + n1 * 14.0; float am = ondas * smoothstep(0.42, 0.62, n1) * cerca; g += vec2(0.83, 0.56) * cos(fa) * 0.07 * am; c *= 1.0 + 0.02 * sin(fa) * am;      // rizos
	// arena pisada: hoyos y montoncitos blandos sin orden, como en una playa usada
	float e1 = 0.06; float h0 = texture(ruido, q * 0.31).r + 0.5 * texture(ruido, q.yx * 0.77 + 0.3).g; float h1 = texture(ruido, (q + vec2(e1, 0.0)) * 0.31).r + 0.5 * texture(ruido, (q.yx + vec2(0.0, e1)) * 0.77 + 0.3).g; float h2 = texture(ruido, (q + vec2(0.0, e1)) * 0.31).r + 0.5 * texture(ruido, (q.yx + vec2(e1, 0.0)) * 0.77 + 0.3).g;
	float bl = ondas * (1.0 - smoothstep(14.0, 45.0, d)); g -= vec2(h1 - h0, h2 - h0) * 1.5 * bl; c *= 1.0 + (h0 - 0.75) * 0.05 * bl;
	float gr = fract(sin(dot(floor(q * 420.0), vec2(12.9898, 78.233))) * 43758.5); c *= mix(1.0, 0.86 + 0.28 * gr, 1.0 - smoothstep(1.5, 5.0, d));      // granos
	float ao = 1.0;
	if (ventana > 0.0) {
		float w = 1.0 - smoothstep(ventana * 0.42, ventana * 0.49, max(abs(q.x - centro.x), abs(q.y - centro.z)));
		if (w > 0.0 && abs(wp.y - centro.y) < 3.5) {
			vec2 u = q / ventana; float e = 1.0 / float(textureSize(huellas, 0).x);
			float h = textureLod(huellas, u, 0.0).r; if (h < 0.01) h = 0.5; float hx = textureLod(huellas, u + vec2(e, 0.0), 0.0).r - textureLod(huellas, u - vec2(e, 0.0), 0.0).r; float hy = textureLod(huellas, u + vec2(0.0, e), 0.0).r - textureLod(huellas, u - vec2(0.0, e), 0.0).r;
			float k = 0.16 / (2.0 * ventana * e);      // la textura guarda de -8 a +8 cm
			float toca = smoothstep(0.004, 0.02, abs(h - 0.5)) * w; g = mix(g, g * 0.55, toca) - vec2(hx, hy) * k * w * 1.55;
			float hondo = clamp((0.5 - h) * 6.0, 0.0, 1.0) * w; ao = 1.0 - 0.55 * hondo; c *= (1.0 - 0.32 * hondo) * (1.0 + 0.10 * clamp((h - 0.5) * 8.0, 0.0, 1.0) * w);      // abajo, arena más fresca y oscura; el borde removido, más claro
		}
	}
	float moja = 0.0; float esp = 0.0;
	if (con_orilla > 0.5) {      // arena mojada que brilla, lámina de agua que sube y se retira, y su encaje de espuma
		if (s > -7.0 && s < 15.0) {
			float va = vaiven(q, n1); float n3 = texture(ruido, q * 0.9).r; moja = smoothstep(-2.8, -0.9, s + (n1 - 0.5) * 1.6); float lam = smoothstep(-0.10, 0.25, s - va);
			c *= mix(vec3(1.0), vec3(0.70, 0.66, 0.62), moja); c = mix(c, c * vec3(0.86, 0.95, 0.98), lam); g *= 1.0 - 0.75 * moja - 0.2 * lam;
			esp = (1.0 - smoothstep(0.05, 0.55 + 0.5 * n2, abs(s - va - 0.25))) * smoothstep(0.36, 0.58, n3 * 0.6 + n2 * 0.4); c = mix(c, vec3(0.80), esp * 0.85);
		}
	}
	vec3 N = normalize(wn + vec3(g.x, 0.0, -g.y * 0.0) + vec3(0.0, 0.0, g.y)); NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	vec2 so = sol_en(wp, vec3(0.0)); float cv = sol_fijo > 0.5 ? mix(0.55, 1.0, so.y) : 1.0;
	float lu = dot(c, vec3(0.3, 0.6, 0.1)); c *= mix(1.0, 0.46 / max(lu, 0.46), 0.8);      // al sol no se quema
	ALBEDO = c; AO = clamp(ao * cv, 0.35, 1.0); AO_LIGHT_AFFECT = 0.45; ROUGHNESS = mix(0.95, 0.30, moja * (1.0 - esp)); SPECULAR = mix(0.15, 0.55, moja); v_f0 = 0.16 * SPECULAR * SPECULAR; v_sol = sol_fijo > 0.5 ? so.x : 1.0;
	EMISSION = c * farolas(wp, vec3(0.0, 1.0, 0.0)) * 0.9;
}
