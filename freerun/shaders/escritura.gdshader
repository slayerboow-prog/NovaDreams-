shader_type spatial;
// Piedra escrita (o página): columnas de signos grabados, alrededor de un disco si se pide. `vivo`: 1 sin leer (late), 0 ya leída.
render_mode blend_mix, depth_draw_opaque, cull_back;
#include "res://shaders/runas.gdshaderinc"
uniform vec2 casillas = vec2(6.0, 9.0);
uniform float vivo = 1.0;
uniform float disco = 0.0;
uniform float pagina = 0.0;          // 1: papel viejo con tinta en vez de surco con luz
uniform float semilla = 0.0;

void fragment() {
	vec2 q = UV * casillas;
	float fila = floor(q.y);
	vec2 c = vec2(q.x + fila * 13.0 + semilla * 31.0, fract(q.y));
	float d = runa(c);
	float hay = step(0.12, azar(vec2(floor(q.x) + semilla, fila + 5.0)));
	float ancho = pagina > 0.5 ? 0.035 : 0.045;
	float aa = max(fwidth(q.y) * 1.1, 0.012);
	float g = (1.0 - smoothstep(ancho, ancho + aa, d)) * hay;
	float surco = (1.0 - smoothstep(ancho, ancho + 0.09, d)) * hay;
	if (disco > 0.5) {
		vec2 k = (UV - vec2(0.5, 0.36)) * vec2(casillas.x / casillas.y, 1.0);
		float r = length(k);
		float a = atan(k.y, k.x);
		float libre = smoothstep(0.205, 0.215, r);
		g *= libre; surco *= libre;
		float lin = min(abs(r - 0.185), min(abs(r - 0.125), abs(r - 0.045)));
		lin = min(lin, max(abs(sin(a * 4.5)) * r * 0.2, max(0.125 - r, r - 0.185)));
		float ap = max(fwidth(r), 0.002);
		g = max(g, 1.0 - smoothstep(0.004, 0.004 + ap * 1.5, lin));
		surco = max(surco, 1.0 - smoothstep(0.004, 0.014, lin));
	}
	float ola = 0.55 + 0.45 * sin(TIME * 1.6 - UV.y * 7.0 + semilla);
	if (pagina > 0.5) {
		float borde = smoothstep(0.0, 0.12, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
		ALBEDO = mix(mix(vec3(0.42, 0.29, 0.15), vec3(0.78, 0.66, 0.46), borde), vec3(0.07, 0.05, 0.05), g * borde);
		EMISSION = vec3(0.12, 0.5, 1.0) * g * borde * vivo * ola * 1.4 + ALBEDO * 0.12;
		ROUGHNESS = 0.95;
	} else {
		ALBEDO = mix(vec3(0.05, 0.04, 0.035), vec3(0.04, 0.12, 0.2), g);
		EMISSION = vec3(0.16, 0.62, 1.0) * g * mix(0.28, 0.5 + 1.3 * ola, vivo);
		ALPHA = clamp(max(g, surco * 0.62), 0.0, 1.0);
		ROUGHNESS = 0.8;
	}
}
