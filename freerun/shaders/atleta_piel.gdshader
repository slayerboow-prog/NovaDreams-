shader_type spatial;
// Piel del atleta: la luz se cuela bajo la superficie (el borde de la sombra se tiñe de rojo), poros, zonas más
// brillantes en frente, nariz y labios, y orejas que dejan pasar el sol. Vale también para el renderizador web.
uniform vec3 tono : source_color = vec3(1.0);
uniform sampler2D color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D mapa_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D mapa_m : hint_default_white, filter_linear_mipmap;   // R oclusión · G aspereza · B zonas finas
uniform float sucio = 0.0;
uniform vec3 polvo : source_color = vec3(0.6, 0.55, 0.48);
uniform sampler2D mugre : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float con_rostro = 0.0;
uniform sampler2D rostro : source_color, filter_linear_mipmap_anisotropic;      // la cara, en HD y con sus propias coordenadas (UV2)
uniform sampler2D rostro_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D poros : filter_linear_mipmap_anisotropic, repeat_enable;      // microrrelieve repetido: RG normal · B altura (1 = liso)
uniform float poro = 0.0;                            // cuánto se marca (0 sin el mapa)
uniform vec2 poro_k = vec2(38.0, 9.0);               // repeticiones en el cuerpo (UV) y en la cara HD (UV2)
uniform float vivo = 1.0;                            // color de piel con sangre: menos pálida, más densa a pleno sol
varying float fina;
varying float hoyo;
#include "res://shaders/atleta_cara.gdshaderinc"
varying vec4 rep;      // posición de reposo (cabeza) y hacia dónde mira la superficie (z)
uniform float hunde = 0.024;      // m que baja el faldón del cuello; sin camiseta baja más, lo sustituye la piel del cuerpo base
void vertex() {
	rep = vec4(0.0);
	// bajo la ropa, junto al cuello: con un brazo en alto la piel asomaba por el canalé. La zona va por UV, que no depende de cómo gire la cabeza
	if (hay_cara > 0.5 && UV.y > 0.085 && UV.y < 0.23) {
		float lado_ = abs(UV.x - 0.38055);
		float tapada = max(smoothstep(0.074, 0.083, lado_) * smoothstep(0.096, 0.104, UV.y), smoothstep(0.136, 0.150, UV.y)) * smoothstep(0.150, 0.125, lado_) * smoothstep(0.23, 0.20, UV.y);
		VERTEX -= NORMAL * hunde * tapada;
	}
	if (hay_cara > 0.5) {
		vec3 o = (a_reposo * vec4(VERTEX, 1.0)).xyz;
		if (o.y > 1.655 && o.z > 0.02) {
			vec3 n = normalize(mat3(a_reposo) * NORMAL);
			rep = vec4(o, n.z);
			VERTEX += mat3(de_reposo) * cara_gen(o, n);
		}
	}
}
void fragment() {
	float lado_uv = abs(UV.x - 0.38055);
	if (hunde > 0.04 && UV.y < 0.135 && lado_uv < 0.20 && lado_uv + 2.2 * UV.y > 0.2132) discard;
	if (hunde > 0.04 && UV.y > 0.08 && UV.y < 0.26 && lado_uv > 0.17 && lado_uv < 0.355 - 1.6 * max(UV.y - 0.20, 0.0)) discard;      // y los brazos hasta la muñequera: la piel vieja asomaba en triángulos por dentro del codo      // sin camiseta, del cuello para abajo manda el cuerpo base
	vec3 m = texture(mapa_m, UV).rgb;
	ALBEDO = mix(texture(color, UV).rgb, texture(rostro, UV2).rgb, COLOR.a * con_rostro) * tono * mix(vec3(1.0, 0.98, 0.97), vec3(1.0), smoothstep(0.0, 0.8, m.r));      // sin cerco rojo bajo la manga
	if (sucio > 0.001) {
		float man = texture(mugre, UV * 5.0).r * 0.6 + texture(mugre, UV * 14.0).b * 0.4;
		ALBEDO = mix(ALBEDO, polvo * 0.85, smoothstep(0.7 - 0.4 * sucio, 1.3 - 0.4 * sucio, man) * (0.2 + 0.35 * sucio));
	}
	NORMAL_MAP = mix(texture(mapa_n, UV).rgb, texture(rostro_n, UV2).rgb, COLOR.a * con_rostro);
	// piel viva: más saturada y algo más oscura (no de cera), con más sangre en las zonas finas (nariz, orejas, mejillas)
	{ float lz = dot(ALBEDO, vec3(0.30, 0.59, 0.11));
	  vec3 v = mix(vec3(lz), ALBEDO, 1.08) * vec3(1.0, 0.975, 0.955) * mix(0.95, 0.83, smoothstep(0.15, 0.60, lz));
	  v *= mix(vec3(1.0), vec3(1.05, 0.95, 0.94), m.b);
	  ALBEDO = mix(ALBEDO, max(v, vec3(0.0)), vivo); }
	// poros y surcos finos: rompen el brillo, que es lo que quita el aspecto de plástico
	hoyo = 0.0;
	if (poro > 0.0) {
		float ca = COLOR.a * con_rostro;
		vec3 pc = mix(texture(poros, UV * poro_k.x).rgb, texture(poros, UV2 * poro_k.y).rgb, ca);
		vec3 pg = mix(texture(poros, UV.yx * poro_k.x * 0.37 + 0.31).rgb, texture(poros, UV2.yx * poro_k.y * 0.37 + 0.31).rgb, ca);
		NORMAL_MAP.xy += ((pc.xy - 0.5) * 0.50 + (pg.xy - 0.5) * 0.30) * poro;
		hoyo = poro * clamp(1.0 - (0.7 * pc.b + 0.3 * pg.b), 0.0, 1.0);
		ALBEDO *= mix(vec3(1.0), vec3(0.76, 0.62, 0.59), 0.62 * hoyo);
	}
	// por dentro de la boca no es piel: el forro de los labios es rosado y el fondo, oscuro
	if (rep.y > 1.722 && rep.y < 1.768 && abs(rep.x) < 0.034) {
		float zf = 0.168 - 17.0 * rep.x * rep.x;
		float forro = smoothstep(0.15, -0.25, rep.w) * step(rep.z, zf - 0.002), hondo = max(smoothstep(0.152, 0.134, rep.z) * smoothstep(0.70, 0.30, rep.w), smoothstep(0.124, 0.108, rep.z));      // sólo lo de dentro: la piel de fuera mira al frente
		ALBEDO = mix(ALBEDO, vec3(0.40, 0.15, 0.15), 0.85 * forro);
		ALBEDO = mix(ALBEDO, vec3(0.055, 0.016, 0.018), hondo);
		hoyo = max(hoyo, max(forro * 0.5, hondo));
	}
	NORMAL_MAP_DEPTH = 1.0;
	AO = max(m.r, 0.75);      // bajo la manga la oclusión pintada es casi negra: al subir la manga se veía una mancha
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = clamp(m.g - 0.08 * poro + 0.45 * hoyo, 0.3, 1.0);
	SPECULAR = 0.35;
	fina = m.b;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	vec3 env = vec3(0.27, 0.14, 0.09);
	vec3 d = clamp((vec3(nl) + env) / (1.0 + env), 0.0, 1.0);
	d = mix(d, d * d * (3.0 - 2.0 * d), 0.35);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += vec3(0.75, 0.16, 0.06) * fina * pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 2.0) * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0), nv = clamp(dot(NORMAL, VIEW), 0.05, 1.0), vh = clamp(dot(VIEW, h), 0.0, 1.0);
	float l = clamp(nl, 0.0, 1.0);
	float a = ROUGHNESS * ROUGHNESS, a2 = a * a, b2 = a2 * 0.2;
	float k = nh * nh * (a2 - 1.0) + 1.0, j = nh * nh * (b2 - 1.0) + 1.0;
	float D = mix(a2 / (PI * k * k), b2 / (PI * j * j), 0.15);      // dos lóbulos: mate ancho y brillo fino de grasa
	float F = 0.028 + 0.972 * pow(1.0 - vh, 5.0);
	SPECULAR_LIGHT += 0.6 * (1.0 - 0.75 * hoyo) * vec3(D * F * l / (4.0 * mix(l, 1.0, a * 0.5) * mix(nv, 1.0, a * 0.5) + 0.001)) * ATTENUATION * LIGHT_COLOR;
}
