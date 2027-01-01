shader_type spatial;
render_mode ambient_light_disabled, shadows_disabled;
#include "reflejo.gdshaderinc"
// El mar: olas cortas, cielo reflejado y brillo del sol; se aplana a lo lejos
uniform float rosa = 0.0;      // laguna salada de Torrevieja
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D m_color : source_color, filter_linear, repeat_disable; uniform float con_color = 0.0; uniform vec3 mapa_t = vec3(0.0, 0.0, 1.0);
uniform sampler2D m_orilla : filter_linear, repeat_disable, hint_default_white; uniform float con_orilla = 0.0;      // metros a la línea de agua (tools/barcelona/orilla.py)
// hasta dónde llega el agua en cada vaivén: se retira 1 m y sube otro tanto por la arena
float vaiven(vec2 p, float n) { return 0.75 * sin(TIME * 0.62 + n * 5.0) + 0.35 * sin(TIME * 0.37 + (p.x + p.y) * 0.06) - 0.1; }
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = distance(wp, CAMERA_POSITION_WORLD); float t = TIME;
	vec2 a = textureLod(ruido, wp.xz * 0.060 + vec2(t * 0.012, t * 0.007), clamp(d / 60.0, 0.0, 4.0)).rg - 0.5; vec2 b = textureLod(ruido, wp.zx * 0.021 - vec2(t * 0.006, -t * 0.004), clamp(d / 160.0, 0.0, 4.0)).gr - 0.5; vec2 e = textureLod(ruido, wp.xz * 0.23 + vec2(-t * 0.03, t * 0.02), clamp(d / 16.0, 0.0, 5.0)).rg - 0.5;
	vec2 o = (a * 0.24 + b * 0.20 + e * 0.13) * mix(1.0, 0.25, smoothstep(60.0, 700.0, d)) * mix(1.0, 0.22, rosa);      // la laguna no tiene oleaje
	vec3 n = normalize(vec3(o.x, 1.0, o.y)); vec3 v = normalize(CAMERA_POSITION_WORLD - wp); float nv = clamp(dot(n, v), 0.0, 1.0); vec3 r = reflect(-v, n); r.y = abs(r.y) + 0.02; r.y = max(r.y, 0.26); r = normalize(r);
	float fr = 0.02 + 0.98 * pow(1.0 - nv, 5.0); vec3 fondo = mix(vec3(0.022, 0.150, 0.190), vec3(0.045, 0.260, 0.275), clamp(o.x * 2.0 + 0.4, 0.0, 1.0));
	if (con_color > 0.5) {      // color real del mar en la foto aérea; fuera del mapa, el azul de mar adentro
		vec2 q = (wp.xz - mapa_t.xy) / mapa_t.z; vec2 bo = min(q, 1.0 - q); vec3 re = textureLod(m_color, clamp(q, 0.002, 0.998), 0.0).rgb; float g = dot(re, vec3(0.3, 0.5, 0.2)); re = max(mix(vec3(g), re, 1.35), vec3(0.0)) * (2.5 + 1.5 * o.x) * aire;
		fondo = mix(fondo, re, smoothstep(-0.02, 0.05, min(bo.x, bo.y)));
	}
	fondo = mix(fondo, mix(vec3(0.66, 0.34, 0.41), vec3(0.74, 0.43, 0.48), clamp(o.x * 2.0 + 0.4, 0.0, 1.0)), rosa) * aire;
	float playa = 1.0; float esp = 0.0;
	if (con_orilla > 0.5) {
		float s = textureLod(m_orilla, (wp.xz - mapa_t.xy) / mapa_t.z, 0.0).r * 31.875 - 16.0;
		if (s < 15.0) {
			float n1 = textureLod(ruido, wp.xz * 0.043, 0.0).r; float n2 = textureLod(ruido, wp.xz * 0.37 + vec2(t * 0.011, -t * 0.008), clamp(d / 40.0, 0.0, 4.0)).g; float n3 = textureLod(ruido, wp.zx * 1.1 - vec2(t * 0.016, 0.0), clamp(d / 22.0, 0.0, 5.0)).r;
			playa = smoothstep(0.0, 9.0, s);
			fondo = mix(vec3(0.50, 0.44, 0.34) * (0.88 + 0.3 * n2), fondo, playa * 0.75 + 0.25 * smoothstep(0.0, 2.5, s));      // se ve la arena del fondo
			float enc = smoothstep(0.34, 0.60, n2 * 0.55 + n3 * 0.45);      // encaje de la espuma
			float f0 = s - vaiven(wp.xz, n1); esp = smoothstep(-0.5, 0.1, f0) * (1.0 - smoothstep(0.3, 1.9, f0)) * enc;
			for (int i = 0; i < 2; i++) {      // dos olitas que vienen, rompen y se deshacen
				float ph = fract(t * 0.085 + float(i) * 0.5 + n1 * 0.55); float f = s - mix(11.0, 0.8, ph);
				esp = max(esp, smoothstep(-0.28, 0.0, f) * (1.0 - smoothstep(0.1, 0.5 + 1.5 * ph, f)) * smoothstep(0.25, 0.7, ph) * mix(0.55, 1.0, enc) * smoothstep(0.36, 0.55, n1 + 0.18 * n2));
			}
		}
	}
	ALBEDO = vec3(0.0); ROUGHNESS = 0.10; SPECULAR = 0.6; NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	EMISSION = mix(fondo, entorno(r, 1.5) * 0.85, min(fr, mix(0.75, 0.38, rosa)) * mix(0.35, 1.0, playa));
	EMISSION = mix(EMISSION, vec3(0.93, 0.95, 0.95) * aire, esp * 0.92);
}
