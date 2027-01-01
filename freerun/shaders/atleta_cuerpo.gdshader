shader_type spatial;
// Piel del cuerpo base (tronco, piernas y pies). Misma luz que atleta_piel; la sombra de la musculatura viene en el color de vértice.
uniform vec3 tono : source_color = vec3(1.0);
uniform sampler2D color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D poros : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mapa_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D mapa_m : hint_default_white, filter_linear_mipmap;      // los de la piel del atleta: en la unión con cuello y brazos la luz es la misma
uniform float poro = 1.0;
uniform float tapado = 0.0;    // 1: lleva camiseta; solo se dibuja la cintura
uniform float vivo = 1.0;
uniform float mete = 0.0;      // m que se encoge el pecho bajo la camiseta: nunca asoma a través de la tela
uniform float calzado = 0.0;   // 1: el pie no se dibuja, lo tapa la zapatilla
uniform float sudor = 0.25;
varying float hoyo;
varying float viejo;      // 1 junto a la piel de siempre
void vertex() { viejo = COLOR.a * mix(0.45, 1.0, smoothstep(0.95, 0.60, COLOR.b)); VERTEX -= NORMAL * mete * COLOR.g; }
void fragment() {
	if (calzado > 0.5 && COLOR.b < 0.5) discard;
	if (COLOR.g > 0.5 && COLOR.b > 0.5 && COLOR.b < 0.56) discard;      // más allá del solape ya está la piel de siempre
	if (tapado > 0.5 && COLOR.g > 0.75) discard;
	float som = mix(COLOR.r * 1.15, 1.0, COLOR.a);
	vec3 m = mix(vec3(1.0, 0.56, 0.0), texture(mapa_m, UV).rgb, COLOR.a);
	m.r = 1.0;      // esa oclusión se midió con la camiseta puesta: aquí oscurecía el brazo justo donde empezaba la manga
	ALBEDO = texture(color, UV).rgb * tono * mix(vec3(1.0, 0.98, 0.97), vec3(1.0), smoothstep(0.0, 0.8, m.r));
	float lz = dot(ALBEDO, vec3(0.30, 0.59, 0.11));
	ALBEDO = mix(ALBEDO, max(mix(vec3(lz), ALBEDO, 1.08) * vec3(1.0, 0.975, 0.955) * mix(0.95, 0.83, smoothstep(0.15, 0.60, lz)), vec3(0.0)), vivo);
	ALBEDO *= pow(vec3(clamp(som, 0.0, 1.15)), vec3(0.72, 0.84, 0.92));      // en los surcos la piel es más rojiza
	vec3 pc = texture(poros, UV * 38.0).rgb, pg = texture(poros, UV.yx * 14.0 + 0.31).rgb;
	NORMAL_MAP = vec3(mix(vec2(0.5), texture(mapa_n, UV).rg, COLOR.a) + ((pc.xy - 0.5) * 0.50 + (pg.xy - 0.5) * 0.30) * poro * mix(0.55, 1.0, COLOR.a), 1.0);      // tronco y piernas: poro más fino que el de la cara
	hoyo = poro * clamp(1.0 - (0.7 * pc.b + 0.3 * pg.b), 0.0, 1.0);
	ALBEDO *= mix(vec3(1.0), vec3(0.76, 0.62, 0.59), 0.62 * hoyo);
	AO = min(clamp(som, 0.5, 1.0), max(m.r, 0.75));
	AO_LIGHT_AFFECT = mix(0.45, 0.25, COLOR.a);
	ROUGHNESS = clamp(m.g - 0.08 * poro - 0.10 * sudor * (1.0 - COLOR.a) + 0.45 * hoyo, 0.3, 1.0);
	SPECULAR = 0.35;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	vec3 env = mix(vec3(0.115, 0.100, 0.090), vec3(0.27, 0.14, 0.09), viejo);      // en un pecho tan ancho la franja roja del borde de la sombra parecía una quemadura
	vec3 d = clamp((vec3(nl) + env) / (1.0 + env), 0.0, 1.0);
	d = mix(d, d * d * (3.0 - 2.0 * d), 0.35);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0), nv = clamp(dot(NORMAL, VIEW), 0.05, 1.0), vh = clamp(dot(VIEW, h), 0.0, 1.0);
	float l = clamp(nl, 0.0, 1.0);
	float a = ROUGHNESS * ROUGHNESS, a2 = a * a, b2 = a2 * 0.2;
	float k = nh * nh * (a2 - 1.0) + 1.0, j = nh * nh * (b2 - 1.0) + 1.0;
	float D = mix(a2 / (PI * k * k), b2 / (PI * j * j), 0.15);      // dos lóbulos: mate ancho y brillo fino de grasa
	float F = 0.028 + 0.972 * pow(1.0 - vh, 5.0);
	SPECULAR_LIGHT += 0.6 * (1.0 - 0.75 * hoyo) * vec3(D * F * l / (4.0 * mix(l, 1.0, a * 0.5) * mix(nv, 1.0, a * 0.5) + 0.001)) * ATTENUATION * LIGHT_COLOR;
}
