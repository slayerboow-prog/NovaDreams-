// Luz de la calle horneada: cientos de farolas y neones sin coste por luz. mapa = (x0, z0, lado)
uniform sampler2D m_luz : source_color, filter_linear, repeat_disable;
uniform sampler2D m_focos : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D m_alto : filter_linear, repeat_disable;
uniform float encendido = 1.0;
uniform float movil = 0.0;           // 1 = móvil: menos lecturas de textura por píxel       // 1 = noche, 0.35 = tarde con las farolas recién encendidas
uniform vec3 mapa = vec3(0.0, 0.0, 1.0);
uniform vec2 cota = vec2(-12.0, 24.0);      // de qué altura a qué altura va la calle en m_alto
vec2 en_mapa(vec2 p) { return (p - mapa.xy) / mapa.z; }
uniform vec3 mapa_t = vec3(0.0, 0.0, 1.0);      // la zona entera: los mapas de color real, aceras y orilla no van por bloques, los de luz y altura sí
vec2 en_todo(vec2 p) { return (p - mapa_t.xy) / mapa_t.z; }
float suelo_en(vec2 p) { return textureLod(m_alto, en_mapa(p), 0.0).r * cota.y + cota.x; }
vec3 farolas_q(vec2 q, float h, vec3 wn) {
	float f = h < 3.0 ? 1.0 : exp(-(h - 3.0) * 0.36);
	vec3 l = texture(m_luz, q).rgb * 1.5; l /= 1.0 + 0.9 * max(l.r, max(l.g, l.b));
	return l * 1.25 * encendido * f * (h < -0.5 ? 0.0 : 1.0) * mix(1.0, 0.75, abs(wn.y));
}
vec3 farolas(vec3 wp, vec3 wn) {
	vec2 q = en_mapa(wp.xz + wn.xz * 0.9);
	if (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) { return vec3(0.0); }
	return farolas_q(q, wp.y - (textureLod(m_alto, q, 0.0).r * cota.y + cota.x), wn);
}

// Cielo visible desde una pared: se mira a 3, 8 y 18 m hacia fuera qué altura tiene lo construido (mapa horneado)
float cielo_pared(vec3 wp, vec3 wn) {
	float v = 1.0; vec2 d = normalize(wn.xz + vec2(1e-4));
	if (movil > 0.5) { float h = textureLod(m_alto, en_mapa(wp.xz + d * 7.0), 0.0).g * 100.0 - 10.0; return 1.0 - clamp((h - wp.y) / 12.0, 0.0, 1.0) * 0.52; }
	for (int i = 0; i < 3; i++) {
		float k = i == 0 ? 3.0 : (i == 1 ? 8.0 : 18.0);
		float h = textureLod(m_alto, en_mapa(wp.xz + d * k), 0.0).g * 100.0 - 10.0;
		v = min(v, 1.0 - clamp((h - wp.y) / (k * 1.7), 0.0, 1.0) * 0.52);
	}
	return v;
}
// Cielo visible desde el suelo: lo que tapan los edificios en cuatro direcciones
float cielo_suelo(vec3 wp) {
	float v = 0.0;
	if (movil > 0.5) { return 0.85; }
	for (int i = 0; i < 4; i++) {
		vec2 d = i == 0 ? vec2(1.0, 0.0) : (i == 1 ? vec2(-1.0, 0.0) : (i == 2 ? vec2(0.0, 1.0) : vec2(0.0, -1.0)));
		float h = textureLod(m_alto, en_mapa(wp.xz + d * 5.0), 0.0).g * 100.0 - 10.0;
		v += 1.0 - clamp((h - wp.y) / 12.0, 0.0, 1.0) * 0.45;
	}
	return v * 0.25;
}

// Sombra del sol calculada de antemano (tools/barcelona/sombras.py). R: sol en el suelo · G: hasta qué altura llega la sombra · B: cielo visible.
// Donde no hay mapa de sombras del motor (móvil, calidad baja) la usan todos los materiales: una lectura en vez de volver a dibujar la ciudad
uniform sampler2D m_sol : filter_linear, repeat_disable, hint_default_white;
uniform float sol_fijo = 0.0;
varying float v_sol;
varying float v_f0;
vec2 sol_q(vec2 q, float h) {
	vec3 s = textureLod(m_sol, q, 0.0).rgb;
	if (h < -1.2) { return vec2(0.0, 0.3); }      // bajo tierra no da el sol
	float alto = smoothstep(-0.45, 0.45, h - s.g * 51.0);
	return vec2(mix(s.r, alto, smoothstep(0.25, 0.9, h)), mix(s.b, 1.0, smoothstep(0.0, 14.0, h)));
}
vec2 sol_en(vec3 wp, vec3 wn) {        // x: sol directo, y: cielo visible
	vec2 q = en_mapa(wp.xz + wn.xz * 0.55);
	if (q.x < 0.004 || q.y < 0.004 || q.x > 0.996 || q.y > 0.996) { return vec2(1.0); }
	return sol_q(q, wp.y - (textureLod(m_alto, q, 0.0).r * cota.y + cota.x));
}
