shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Ropa del atleta: relieve horneado (pliegues, dobladillos, pespuntes), trama del tejido de cerca y pelusa en los bordes.
uniform vec3 tinte : source_color = vec3(0.1);
uniform vec3 hilo : source_color = vec3(0.3);
uniform vec3 estampado : source_color = vec3(0.85);
uniform sampler2D mapa_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform float sombra_min : hint_range(0.0, 1.0) = 0.0;   // la oclusión se midió con piernas y brazos quietos: al abrirlos no puede quedar negra
uniform sampler2D mapa_m : hint_default_white, filter_linear_mipmap_anisotropic;   // R oclusión · G roce · B pespunte
uniform sampler2D trama : hint_default_white, filter_linear_mipmap_anisotropic;     // RG relieve · B hilo
uniform sampler2D logo : hint_default_black, filter_linear_mipmap_anisotropic;
uniform vec4 pecho = vec4(-9.0, -9.0, 1.0, 0.0);     // centro UV, tamaño
uniform vec4 espalda = vec4(-9.0, -9.0, 1.0, 0.0);
uniform float repite = 12.0;
uniform float fuerza_trama = 0.6;
uniform float aspereza = 0.88;
uniform float roce = 0.5;
uniform float relieve = 1.0;
uniform sampler2D arrugas : hint_normal, filter_linear_mipmap_anisotropic;    // pliegues de postura
uniform float encoge = 0.0;        // 0 erguido · 1 tronco recogido (lo mueve AtletaTela)
uniform float brazos = 0.0;        // 0 brazos abajo · 1 arriba
uniform float sol = 0.7;            // parte de la luz directa que devuelve la tela
uniform float adelanto = 0.0;      // metros que el bajo gana en profundidad: el pantalón nunca asoma a través
uniform float agrupa = 0.0;        // 1 = rodillas al pecho: ese adelanto llega hasta la cintura
uniform float sucio = 0.0;         // 0 limpia · 1/3, 2/3 y 1: los tres niveles (Suciedad)
uniform vec3 polvo : source_color = vec3(0.6, 0.55, 0.48);
uniform sampler2D mugre : hint_default_black, filter_linear_mipmap, repeat_enable;     // R manchas · G grano · B cerco
uniform float viento = 0.0;        // 0 en calma · 1 a la carrera: el aire riza el cuerpo de la camiseta (AtletaTela)
uniform float ola = 0.0;           // por dónde va el rizo
varying vec3 zona;
// Pliegues verticales que el aire mueve por delante y por detrás. x altura (0..1) · yz pendiente en la tela
vec3 rizo(vec2 uv) {
	float lado = abs(fract(uv.x * 2.0) - 0.474) * 2.0;      // 0 en medio del pecho o de la espalda · ~0,8 en la costura
	float k = smoothstep(0.70, 0.97, uv.y) * (1.0 - smoothstep(0.42, 0.67, lado));
	float a = uv.x * 78.0 + sin(uv.y * 17.0 - ola * 1.7) * 1.3 - ola;
	float b = uv.x * 41.0 - uv.y * 24.0 + ola * 1.4;
	float h = 0.62 * (0.5 + 0.5 * sin(a)) + 0.38 * (0.5 + 0.5 * sin(b));
	vec2 d = vec2(0.31 * cos(a) * 78.0 + 0.19 * cos(b) * 41.0, 0.31 * cos(a) * cos(uv.y * 17.0 - ola * 1.7) * 22.0 - 0.19 * cos(b) * 24.0);
	return vec3(h, d / 1.5) * k;
}
// Muslos con el pantalón puesto: cadera, rodilla (w = cuánto actúa), delante y afuera de cada uno. La tela se queda siempre por fuera.
uniform vec4 muslo_a[2]; uniform vec4 muslo_b[2]; uniform vec4 muslo_f[2]; uniform vec4 muslo_x[2];
const vec4 GORDO = vec4(0.160, 0.106, 0.110, 0.0);      // delante, detrás, a los lados
vec3 fuera_del_muslo(vec3 p, vec2 uv) {
	float an = uv.x > 0.483 ? (uv.x - 0.7375) / 0.19 : 2.0 + (uv.x - 0.2415) / 0.1775;      // vuelta al cuerpo: 0 delante, 1 su izquierda, 2 detrás
	vec2 d = vec2(sin(an * 1.5708), cos(an * 1.5708));
	for (int i = 0; i < 2; i++) {
		if (muslo_b[i].w < 0.01) continue;
		vec3 eje = muslo_b[i].xyz - muslo_a[i].xyz;
		float u = dot(p - muslo_a[i].xyz, eje) / dot(eje, eje);
		if (u < -0.12 || u > 1.05) continue;
		vec3 r = p - muslo_a[i].xyz - eje * u;
		float lado = i == 0 ? 1.0 : -1.0;
		vec2 h = normalize(vec2(lado * max(d.x * lado, -0.25), d.y));
		vec2 g = vec2(GORDO.z, mix(GORDO.y, GORDO.x, 0.5 + 0.5 * h.y)) * smoothstep(-0.12, 0.10, u) * muslo_b[i].w + 0.0001;
		vec2 q = vec2(dot(r, muslo_x[i].xyz), dot(r, muslo_f[i].xyz)) / g;
		float c = dot(q, q) - 1.0;
		if (c >= 0.0) continue;
		vec2 e = h / g;
		float a = dot(e, e);
		float b = dot(q, e);
		float s = min((-b + sqrt(b * b - a * c)) / a, 0.30);
		p += (muslo_x[i].xyz * h.x + muslo_f[i].xyz * h.y) * s;
	}
	return p;
}
varying float estampa;              // 1 en el logotipo (o en el polvo): refleja la luz entera
uniform float corte = 9.0;      // m: por encima de esta altura (en reposo) la tela no se dibuja; ahí va la cinturilla
varying float alto_r;
void vertex() {
	alto_r = UV2.x;      // altura en reposo, guardada por CuerpoBase: VERTEX ya viene animado y en un mortal cortaba las perneras
	zona = COLOR.rgb;
	if (viento > 0.001) VERTEX += NORMAL * rizo(UV).x * 0.009 * viento;
	if (muslo_a[0].w > 0.5 && UV.y > 0.80) VERTEX = mix(VERTEX, fuera_del_muslo(VERTEX, UV), smoothstep(0.80, 0.87, UV.y));
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - adelanto * max(COLOR.b, 1.6 * agrupa * smoothstep(0.02, 0.25, COLOR.r)) / max(length(v.xyz), 0.2)), 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;      // siempre: si no se escribe, la pieza desaparece
}
float marca(vec2 uv, vec4 r) {
	vec2 q = (uv - r.xy) / r.z + 0.5;
	return any(lessThan(q, vec2(0.0))) || any(greaterThan(q, vec2(1.0))) ? 0.0 : texture(logo, q).r;
}
void fragment() {
	if (alto_r > corte) discard;
	// Donde la postura dobla mucho la tela (entrepierna, pliegue del muslo) la normal acaba mirando hacia dentro y la prenda
	// cogía el sol del otro lado: un parche blanco. Ahí manda la cara real del triángulo.
	vec3 cara = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	cara *= dot(cara, VIEW) < 0.0 ? -1.0 : 1.0;
	NORMAL = normalize(mix(cara, NORMAL, smoothstep(-0.05, 0.35, dot(cara, NORMAL)) * smoothstep(-0.3, 0.05, dot(NORMAL, VIEW))));
	vec3 m = texture(mapa_m, UV).rgb;
	m.r = sombra_min + (1.0 - sombra_min) * m.r;
	vec3 t = texture(trama, UV * repite).rgb;
	vec2 n = texture(mapa_n, UV).rg * 2.0 - 1.0;
	float lg = max(marca(UV, pecho), marca(UV, espalda));
	// La tira que cierra la costura del costado salta de un borde al otro de la textura en un par de milímetros: ahí, tela lisa
	if (length(dFdx(UV)) + length(dFdy(UV)) > 8.0 * (length(dFdx(VERTEX)) + length(dFdy(VERTEX)))) { lg = 0.0; n = vec2(0.0); m = vec3(0.97, 0.55, 0.0); }
	vec2 nt = (t.rg * 2.0 - 1.0) * fuerza_trama * (1.0 - 0.6 * lg);
	float pl = clamp(zona.r * encoge + zona.g * brazos, 0.0, 1.0) * step(0.0001, adelanto);
	vec2 s = n * relieve * (1.0 - 0.35 * pl) + nt + (texture(arrugas, UV * 3.2).rg * 2.0 - 1.0) * pl * 0.4;
	if (viento > 0.001) s -= rizo(UV).yz * 0.009 * viento;
	NORMAL_MAP = vec3(s * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	float hebra = mix(1.0, t.b * 2.0, 0.55);
	vec3 c = tinte * hebra * (1.0 + (m.g - 0.52) * roce * 2.0);
	c = mix(c, estampado * mix(1.0, hebra, 0.35), lg);
	c = mix(c, hilo, m.b * 0.85);
	estampa = lg;
	if (sucio > 0.001) {
		// polvo: nube ancha y suave + restregones finos, roto por el grano del tejido
		float nube = smoothstep(0.75 - 0.75 * sucio, 1.35 - 0.60 * sucio, texture(mugre, UV * 2.6).r);
		float roz = smoothstep(0.62 - 0.30 * sucio, 1.05, texture(mugre, UV * 3.7 + 0.31).b);
		float grano = 0.35 + 1.3 * texture(mugre, UV * 17.0).g;
		float k = clamp((nube * (0.26 + 0.42 * sucio) + roz * 0.38 * sqrt(sucio) + 0.12 * sucio) * grano * (0.7 + 0.6 * t.b), 0.0, 0.78);
		c = mix(c, polvo * mix(0.8, 1.0, hebra * 0.5), k);
		estampa = max(lg * (1.0 - k), k);
	}
	float f = pow(1.0 - clamp(max(dot(NORMAL, VIEW), dot(cara, VIEW)), 0.0, 1.0), 3.0);
	c += (tinte + 0.02) * f * 0.7;                    // pelusa: el borde de la tela recoge luz
	float dentro = FRONT_FACING ? 1.0 : 0.80;      // el revés de la prenda está en penumbra
	ALBEDO = c * mix(0.32, 1.0, smoothstep(0.15, 0.95, FRONT_FACING ? m.r : 0.8)) * dentro;
	if (!FRONT_FACING) EMISSION = c * mix(0.16, 0.55, m.r);      // la luz atraviesa la tela: por dentro se ve tejido, no un hueco negro
	AO = FRONT_FACING ? m.r : 0.9;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(aspereza, 0.62, lg);
	SPECULAR = 0.05 * dentro;
}
// Tejido teñido: a pleno sol se traga parte de la luz, así el negro sigue siendo negro.
void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI * mix(sol, 0.85, estampa);
}
