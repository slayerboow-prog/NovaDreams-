shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Ropa del atleta: relieve horneado (pliegues, dobladillos, pespuntes), trama del tejido de cerca y pelusa en los bordes.
uniform vec3 tinte : source_color = vec3(0.1);
uniform vec3 hilo : source_color = vec3(0.3);
uniform vec3 estampado : source_color = vec3(0.85);
uniform sampler2D mapa_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D mapa_m : hint_default_white, filter_linear_mipmap_anisotropic;   // R oclusión · G roce · B pespunte
uniform sampler2D trama : hint_default_white, filter_linear_mipmap_anisotropic;     // RG relieve · B hilo
uniform sampler2D logo : hint_default_black, filter_linear_mipmap_anisotropic;
uniform sampler2D logo_h : hint_default_black, filter_linear_mipmap_anisotropic;   // altura del hilo del bordado
uniform float bordado = 0.0;       // 1: el logotipo va bordado, con sus colores (RGBA) y su relieve; el dibujo es el doble de ancho que de alto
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
// Desgaste: qué zonas toca el suelo y cuánto (Suciedad). Mapas hechos sobre el cuerpo en 3D (tools/atleta/desgaste.py)
uniform sampler2D mapa_tierra : hint_default_black, filter_linear_mipmap;      // RGB delante, detrás, costados · A ruido
uniform sampler2D mapa_roto : hint_default_white, filter_linear_mipmap;        // R cuándo se abre · G cuándo caen las hebras · B se ve a través
uniform vec3 mancha = vec3(0.0);
uniform vec3 polvos[3] : source_color;      // color de la suciedad de cada zona: depende de dónde se manchó
uniform float mojado = 0.0;        // 0 seca · 1 empapada
uniform float pernera = 0.0;       // 1 en el pantalón: el bajo va pegado al tobillo y se abre al correr
uniform float roto = 0.0;          // 0 nueva · 1 destrozada
uniform vec3 hebra_rota : source_color = vec3(0.62, 0.60, 0.56);
uniform vec3 carne : source_color = vec3(0.70, 0.49, 0.40);
uniform float hebra_vista = 0.9;   // cuánto se distingue cada hilo
uniform float lavado = 0.22;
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
// Tiras de cincha: 3 cuerdas de 9 nudos que mueve AtletaTiras. UV2 dice qué tira, a qué altura y en qué lado del ancho.
uniform float tiras = 0.0;
uniform vec3 tira_p[27]; uniform vec3 tira_a[3]; uniform vec3 tira_f[3];
const float GRUESO = 0.0026;
varying float estampa; varying float cincha;              // 1 en el logotipo (o en el polvo): refleja la luz entera
void vertex() {
	zona = COLOR.rgb;
	if (viento > 0.001) {
		float corre = smoothstep(0.30, 0.85, viento);
		if (pernera > 0.5) {      // quieto, pegado; corriendo, el bajo se abre y ondula
			float k = smoothstep(0.66, 0.80, UV.y) * (1.0 - smoothstep(0.90, 0.955, UV.y)) * corre;      // el puño elástico no se mueve: ondula la tela de encima
			VERTEX += NORMAL * k * 0.45 * (0.010 + 0.008 * sin(UV.x * 57.0 - ola * 1.3) + 0.005 * sin(UV.x * 31.0 + UV.y * 60.0 - ola * 2.1));
		} else VERTEX += NORMAL * (rizo(UV).x * 0.009 * viento + 0.004 * corre * smoothstep(0.84, 0.985, UV.y) * (1.0 - smoothstep(0.42, 0.67, abs(fract(UV.x * 2.0) - 0.474) * 2.0)));      // nada en la costura del costado: se abriría
	}
	if (muslo_a[0].w > 0.5 && UV.y > 0.80) VERTEX = mix(VERTEX, fuera_del_muslo(VERTEX, UV), smoothstep(0.80, 0.87, UV.y));
	cincha = step(0.5, UV2.x);
	if (tiras > 0.5 && UV2.x > 0.5) {
		int k = int(UV2.x) - 1;
		float t = clamp((UV2.x - float(k) - 1.0) / 0.9, 0.0, 1.0) * 8.0;
		int i = min(int(t), 7); float f = t - float(i);
		vec3 p1 = tira_p[k * 9 + i], p2 = tira_p[k * 9 + i + 1];
		vec3 p0 = i > 0 ? tira_p[k * 9 + i - 1] : p1 * 2.0 - p2; vec3 p3 = i < 7 ? tira_p[k * 9 + i + 2] : p2 * 2.0 - p1;
		vec3 m1 = (p2 - p0) * 0.5, m2 = (p3 - p1) * 0.5;
		float f2 = f * f, f3 = f2 * f;
		vec3 q = p1 * (2.0 * f3 - 3.0 * f2 + 1.0) + m1 * (f3 - 2.0 * f2 + f) + p2 * (3.0 * f2 - 2.0 * f3) + m2 * (f3 - f2);
		vec3 d = normalize(p1 * (6.0 * f2 - 6.0 * f) + m1 * (3.0 * f2 - 4.0 * f + 1.0) + p2 * (6.0 * f - 6.0 * f2) + m2 * (3.0 * f2 - 2.0 * f));
		vec3 a = normalize(tira_a[k] - d * dot(tira_a[k], d));
		vec3 n;
		float s0 = dot(cross(tira_a[k], normalize(tira_p[k * 9 + 1] - tira_p[k * 9])), tira_f[k]) < 0.0 ? -1.0 : 1.0; n = cross(a, d) * s0;
		float cara = step(0.5, UV2.y);
		VERTEX = q + a * (UV2.y - cara) + n * (cara * GRUESO);
		NORMAL = n * (cara * 2.0 - 1.0); TANGENT = a; BINORMAL = -d;
	}
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - (PROJECTION_MATRIX[3][3] > 0.5 ? 0.0 : adelanto) * smoothstep(0.0, 0.3, dot(normalize(MODELVIEW_NORMAL_MATRIX * NORMAL), -normalize(v.xyz))) * max(COLOR.b, 1.6 * agrupa * smoothstep(0.02, 0.25, COLOR.r)) / max(length(v.xyz), 0.2)), 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;      // siempre: si no se escribe, la pieza desaparece
}
// Sitio dentro del bordado: x, y (0..1) y 1 si cae dentro
vec3 sitio(vec2 uv, vec4 r) {
	vec2 q = (uv - r.xy) / (r.z * vec2(1.0, r.w > 0.0 ? r.w : 0.43)) + 0.5;
	return vec3(q, any(lessThan(q, vec2(0.0))) || any(greaterThan(q, vec2(1.0))) ? 0.0 : 1.0);
}
float marca(vec2 uv, vec4 r) {
	if (bordado > 0.5) { vec3 b = sitio(uv, r); return texture(logo, b.xy).a * b.z; }
	vec2 q = (uv - r.xy) / r.z + 0.5;
	return any(lessThan(q, vec2(0.0))) || any(greaterThan(q, vec2(1.0))) ? 0.0 : texture(logo, q).r;
}
void fragment() {
	// Donde la postura dobla mucho la tela (entrepierna, pliegue del muslo) la normal acaba mirando hacia dentro y la prenda
	// cogía el sol del otro lado: un parche blanco. Ahí manda la cara real del triángulo.
	vec3 cara = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	cara *= dot(cara, VIEW) < 0.0 ? -1.0 : 1.0;
	NORMAL = normalize(mix(cara, NORMAL, smoothstep(-0.05, 0.35, dot(cara, NORMAL)) * smoothstep(-0.3, 0.05, dot(NORMAL, VIEW))));
	vec3 m = texture(mapa_m, UV).rgb;
	vec3 t = texture(trama, UV * repite).rgb;
	vec2 n = texture(mapa_n, UV).rg * 2.0 - 1.0;
	float lg = max(marca(UV, pecho), marca(UV, espalda));
	// La tira que cierra la costura del costado salta de un borde al otro de la textura en un par de milímetros: ahí, tela lisa
	if (length(dFdx(UV)) + length(dFdy(UV)) > 8.0 * (length(dFdx(VERTEX)) + length(dFdy(VERTEX)))) { lg = 0.0; n = vec2(0.0); m = vec3(0.97, 0.55, 0.0); }
	vec2 nt = (t.rg * 2.0 - 1.0) * fuerza_trama * (1.0 - 0.6 * lg);
	float pl = clamp(zona.r * encoge + zona.g * brazos, 0.0, 1.0) * step(0.0001, adelanto);
	vec2 s = n * relieve * (1.0 - 0.35 * pl) + nt + (texture(arrugas, UV * 3.2).rg * 2.0 - 1.0) * pl * 0.4;
	if (viento > 0.001 && pernera < 0.5) s -= rizo(UV).yz * 0.009 * viento;
	vec3 hc = vec3(0.0); float hundido = 0.0;
	if (bordado > 0.5) {
		vec3 b1 = sitio(UV, pecho), b2 = sitio(UV, espalda); vec2 q = b2.z > 0.5 ? b2.xy : b1.xy; float en = max(b1.z, b2.z);
		vec4 lc = texture(logo, q); hc = lc.rgb * mix(0.36, 0.80, smoothstep(0.15, 0.95, texture(logo_h, q).r));
		vec2 e = vec2(1.0 / 1024.0, 1.0 / 512.0);
		vec2 d = vec2(texture(logo_h, q + vec2(e.x, 0.0)).r - texture(logo_h, q - vec2(e.x, 0.0)).r, texture(logo_h, q + vec2(0.0, e.y)).r - texture(logo_h, q - vec2(0.0, e.y)).r);
		s = mix(s, n * relieve * 0.7, lg) - d * 4.0 * en * vec2(1.0, 1.0);
		hundido = en * clamp(textureLod(logo, q - vec2(0.004, 0.012), 3.5).a - lg, 0.0, 1.0);      // la puntada tira de la tela y le da sombra
	}
	float cordon = 1.0;
	if (cincha > 0.5) {      // cincha de nailon: espiga apretada, canto cosido y algo más clara que el pantalón
		float x = UV2.y - step(0.5, UV2.y); float y = (UV2.x - floor(UV2.x));
		float lejos = 1.0 - smoothstep(0.15, 0.6, fwidth(x) * 700.0 / 3.14);
		float ola2 = sin((abs(fract(x * 190.0) - 0.5) * 1.6 + y * 130.0) * 6.283);
		cordon = 1.36 * (1.0 + 0.13 * ola2 * lejos) * mix(0.62, 1.0, smoothstep(0.0125, 0.0112, abs(x)));
		s = n * relieve * 0.4 + vec2(0.0, 0.35 * ola2 * lejos);
	}
	NORMAL_MAP = vec3(s * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	float hebra = mix(1.0, t.b * 2.0, hebra_vista);
	// lavado: la tela se aclara a rodales y donde los pliegues rozan
	float lavada = texture(mugre, UV * vec2(1.7, 1.2) + 0.37).r;
	hebra *= 1.0 + (lavada - 0.42) * lavado;
	vec3 c = tinte * hebra * (1.0 + (m.g - 0.52) * roce * 2.0);
	c *= (1.0 - 0.45 * hundido) * cordon;
	c = bordado > 0.5 ? mix(c, hc, lg) : mix(c, estampado * mix(1.0, hebra, 0.35), lg);
	c = mix(c, hilo, min(m.b, 0.65) * 0.85);
	float refl = smoothstep(0.80, 0.93, m.b) * step(0.5, pernera);      // marcas reflectantes de la solapa
	c = mix(c, vec3(0.52, 0.54, 0.58), refl);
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
	float piel_v = 0.0;
	if (mancha.x + mancha.y + mancha.z > 0.003) {
		// tierra: nace donde toca el suelo, se difumina hacia arriba y se queda más en unas partes del tejido que en otras
		vec4 tz = texture(mapa_tierra, UV);
		if (pernera > 0.5) tz = mix(tz, vec4(0.05, 0.75, 0.0, texture(mapa_tierra, UV.yx * vec2(1.7, 0.9) + 0.2).a), smoothstep(0.4, 0.6, zona.r));
		float z = clamp(dot(tz.rgb, mancha), 0.0, 1.15);
		vec3 pz = tz.rgb * mancha + vec3(0.0001); vec3 polvo_z = (polvos[0] * pz.x + polvos[1] * pz.y + polvos[2] * pz.z) / (pz.x + pz.y + pz.z);
		float grano = texture(mugre, UV * 17.0).g; float mo = texture(mugre, UV * 2.6).r;
		float q = tz.a - (1.0 - 0.445 * min(z, 1.0)) + (mo - 0.42) * 0.22;      // velo fino que se va perdiendo y, dentro, el cuerpo de la mancha
		float k = (0.42 * smoothstep(-0.26, 0.12, q) + 0.40 * smoothstep(-0.05, 0.42, q)) * mix(0.55, 1.25, grano) * smoothstep(0.0, 0.25, z);
		// seca y clara donde es fina, oscura y húmeda donde se ha empapado
		float humeda = smoothstep(0.45, 0.95, mo * 0.8 + z * 0.35 - tz.a * 0.25);
		vec3 seca = mix(polvo_z, vec3(dot(polvo_z, vec3(0.3, 0.55, 0.15))), 0.25) * 1.2;
		vec3 tierra = mix(seca, polvo_z * vec3(0.44, 0.42, 0.40), humeda * 0.8) * mix(0.70, 1.10, t.b) * (0.86 + 0.28 * grano);
		c = mix(c, tierra, k * mix(1.0, 0.55, lg));
		estampa = max(estampa, k * 0.75);
	}
	if (roto > 0.01) {
		vec3 r = texture(mapa_roto, UV).rgb;
		float ro = min(roto, 0.97);
		float d = ro - r.r;
		float abre = smoothstep(0.0, 0.035, d) * step(r.r, 0.985);
		float cae = smoothstep(0.0, 0.045, ro - r.g);
		float orilla = smoothstep(-0.07, 0.0, d) * (1.0 - abre) * step(r.r, 0.985);
		c = mix(c, mix(c, hebra_rota, 0.28) * (0.85 + 0.6 * t.b), orilla);
		// el agujero es agujero: debajo está el cuerpo en su propia malla (atleta_carne) y en el borde los jirones (atleta_jiron)
		if (abre * cae > 0.5) discard;
		c = mix(c, mix(c, hebra_rota, 0.55) * mix(0.45, 1.0, t.b), abre);
		// el borde se levanta y se enrolla
		vec2 e = vec2(1.0 / 1024.0, 0.0);
		vec2 gr = vec2(texture(mapa_roto, UV + e.xy).r - r.r, texture(mapa_roto, UV + e.yx).r - r.r);
		NORMAL_MAP.xy += clamp(gr * 3.0, -0.4, 0.4) * smoothstep(-0.22, -0.02, d) * (1.0 - abre);
	}
	float f = (1.0 - piel_v) * pow(1.0 - clamp(max(dot(NORMAL, VIEW), dot(cara, VIEW)), 0.0, 1.0), 3.0);
	c += (tinte + 0.02) * f * 0.7;                    // pelusa: el borde de la tela recoge luz
	float dentro = FRONT_FACING ? 1.0 : 0.80;      // el revés de la prenda está en penumbra
	ALBEDO = c * mix(0.32, 1.0, smoothstep(0.15, 0.95, FRONT_FACING ? m.r : 0.8)) * dentro;
	if (!FRONT_FACING) EMISSION = c * 0.16;      // la luz atraviesa la tela: por dentro se ve tejido, no un hueco negro
	AO = FRONT_FACING ? m.r : 0.9;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(aspereza, bordado > 0.5 ? 0.48 : 0.62, lg);
	SPECULAR = mix(0.05, bordado > 0.5 ? 0.35 : 0.05, lg) * dentro;
	if (mojado > 0.004) {                              // se seca a rodales: primero lo alto de los pliegues
		float h = smoothstep(0.0, 0.45, mojado * 1.45 - (1.0 - lavada) * 0.45) * (1.0 - piel_v);
		ALBEDO *= mix(1.0, 0.42, h); ROUGHNESS = mix(ROUGHNESS, 0.34, h); SPECULAR = mix(SPECULAR, 0.45, h);
	}
}
// Tejido teñido: a pleno sol se traga parte de la luz, así el negro sigue siendo negro.
void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI * mix(sol, 0.85, estampa);
}
