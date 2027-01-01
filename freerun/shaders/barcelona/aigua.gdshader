shader_type spatial;
render_mode ambient_light_disabled, shadows_disabled;
#include "reflejo.gdshaderinc"
// El mar: olas cortas, cielo reflejado y brillo del sol; se aplana a lo lejos
uniform float rosa = 0.0;      // laguna salada de Torrevieja
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D m_color : source_color, filter_linear, repeat_disable; uniform float con_color = 0.0; uniform vec3 mapa = vec3(0.0, 0.0, 1.0);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = distance(wp, CAMERA_POSITION_WORLD); float t = TIME;
	vec2 a = textureLod(ruido, wp.xz * 0.060 + vec2(t * 0.012, t * 0.007), clamp(d / 60.0, 0.0, 4.0)).rg - 0.5; vec2 b = textureLod(ruido, wp.zx * 0.021 - vec2(t * 0.006, -t * 0.004), clamp(d / 160.0, 0.0, 4.0)).gr - 0.5; vec2 e = textureLod(ruido, wp.xz * 0.23 + vec2(-t * 0.03, t * 0.02), clamp(d / 16.0, 0.0, 5.0)).rg - 0.5;
	vec2 o = (a * 0.24 + b * 0.20 + e * 0.13) * mix(1.0, 0.25, smoothstep(60.0, 700.0, d)) * mix(1.0, 0.22, rosa);      // la laguna no tiene oleaje
	vec3 n = normalize(vec3(o.x, 1.0, o.y)); vec3 v = normalize(CAMERA_POSITION_WORLD - wp); float nv = clamp(dot(n, v), 0.0, 1.0); vec3 r = reflect(-v, n); r.y = abs(r.y) + 0.02; r.y = max(r.y, 0.26); r = normalize(r);
	float fr = 0.02 + 0.98 * pow(1.0 - nv, 5.0); vec3 fondo = mix(vec3(0.022, 0.150, 0.190), vec3(0.045, 0.260, 0.275), clamp(o.x * 2.0 + 0.4, 0.0, 1.0));
	if (con_color > 0.5) {      // color real del mar en la foto aérea; fuera del mapa, el azul de mar adentro
		vec2 q = (wp.xz - mapa.xy) / mapa.z; vec2 bo = min(q, 1.0 - q); vec3 re = textureLod(m_color, clamp(q, 0.002, 0.998), 0.0).rgb; float g = dot(re, vec3(0.3, 0.5, 0.2)); re = max(mix(vec3(g), re, 1.35), vec3(0.0)) * (2.5 + 1.5 * o.x) * aire;
		fondo = mix(fondo, re, smoothstep(-0.02, 0.05, min(bo.x, bo.y)));
	}
	fondo = mix(fondo, mix(vec3(0.66, 0.34, 0.41), vec3(0.74, 0.43, 0.48), clamp(o.x * 2.0 + 0.4, 0.0, 1.0)), rosa) * aire;
	ALBEDO = vec3(0.0); ROUGHNESS = 0.10; SPECULAR = 0.6; NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = mix(fondo, entorno(r, 1.5) * 0.85, min(fr, mix(0.75, 0.38, rosa)));
}
