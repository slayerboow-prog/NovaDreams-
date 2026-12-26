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
varying float fina;
void fragment() {
	vec3 m = texture(mapa_m, UV).rgb;
	ALBEDO = mix(texture(color, UV).rgb, texture(rostro, UV2).rgb, COLOR.a * con_rostro) * tono * mix(vec3(1.0, 0.98, 0.97), vec3(1.0), smoothstep(0.0, 0.8, m.r));      // sin cerco rojo bajo la manga
	if (sucio > 0.001) {
		float man = texture(mugre, UV * 5.0).r * 0.6 + texture(mugre, UV * 14.0).b * 0.4;
		ALBEDO = mix(ALBEDO, polvo * 0.85, smoothstep(0.7 - 0.4 * sucio, 1.3 - 0.4 * sucio, man) * (0.2 + 0.35 * sucio));
	}
	NORMAL_MAP = mix(texture(mapa_n, UV).rgb, texture(rostro_n, UV2).rgb, COLOR.a * con_rostro);
	NORMAL_MAP_DEPTH = 1.0;
	AO = max(m.r, 0.75);      // bajo la manga la oclusión pintada es casi negra: al subir la manga se veía una mancha
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = clamp(m.g, 0.3, 1.0);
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
	SPECULAR_LIGHT += 0.6 * vec3(D * F * l / (4.0 * mix(l, 1.0, a * 0.5) * mix(nv, 1.0, a * 0.5) + 0.001)) * ATTENUATION * LIGHT_COLOR;
}
