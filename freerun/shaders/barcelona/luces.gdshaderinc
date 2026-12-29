// Luz de la calle horneada: cientos de farolas y neones sin coste por luz. mapa = (x0, z0, lado)
uniform sampler2D m_luz : source_color, filter_linear, repeat_disable;
uniform sampler2D m_focos : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D m_alto : filter_linear, repeat_disable;
uniform float encendido = 1.0;       // 1 = noche, 0.35 = tarde con las farolas recién encendidas
uniform vec3 mapa = vec3(0.0, 0.0, 1.0);
vec2 en_mapa(vec2 p) { return (p - mapa.xy) / mapa.z; }
float suelo_en(vec2 p) { return textureLod(m_alto, en_mapa(p), 0.0).r * 24.0 - 12.0; }
vec3 farolas(vec3 wp, vec3 wn) {
	vec2 q = en_mapa(wp.xz + wn.xz * 0.9);
	if (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) { return vec3(0.0); }
	float h = wp.y - (textureLod(m_alto, q, 0.0).r * 24.0 - 12.0);
	float f = h < 3.0 ? 1.0 : exp(-(h - 3.0) * 0.36);
	vec3 l = texture(m_luz, q).rgb * 1.5; l /= 1.0 + 0.9 * max(l.r, max(l.g, l.b));
	return l * 1.25 * encendido * f * (h < -0.5 ? 0.0 : 1.0) * mix(1.0, 0.75, abs(wn.y));
}
