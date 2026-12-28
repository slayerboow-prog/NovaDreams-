shader_type spatial;
#include "res://shaders/grietas.gdshaderinc"
// Hormigón arquitectónico de FREERUN CREATOR: paneles prefabricados con junta hundida, taladros de
// encofrado en las esquinas del panel, tono propio por panel, manchas de agua y cantos gastados.
// Coordenadas de mundo (sin UV). Una sola textura de grano: barato en móvil.

uniform vec4 albedo : source_color = vec4(0.62, 0.61, 0.58, 1.0);
uniform vec4 albedo2 : source_color = vec4(0.5, 0.49, 0.47, 1.0);
uniform vec2 panel = vec2(1.5, 1.5);      // tamaño del panel (m) en las caras verticales
uniform vec2 slab = vec2(1.5, 1.5);       // tamaño de la losa en las caras de arriba
uniform float joint_dark = 0.5;
uniform float holes = 1.0;
uniform float roughness_value = 0.86;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tex_avg = vec3(0.5);
uniform float tex_scale = 0.3;
uniform float tex_strength = 0.8;

varying vec3 wpos;
varying vec3 wnorm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(wnorm);
	bool flatf = n.y > 0.6;
	vec2 uv = flatf ? wpos.xz : (n.x > n.z ? wpos.zy : wpos.xy);
	vec2 ps = flatf ? slab : panel;
	vec2 q = uv / ps;
	vec2 cell = floor(q);
	vec2 f = fract(q);
	float tone = hash21(cell + (flatf ? 3.0 : 17.0));
	vec3 c = mix(albedo.rgb, albedo2.rgb, tone * 0.55 + vnoise(uv * 0.55) * 0.35);
	// junta hundida: línea oscura y filo claro al lado (parece un bisel)
	vec2 d = min(f, 1.0 - f) * ps;
	float dj = min(d.x, d.y);
	float fw = max(max(fwidth(uv.x), fwidth(uv.y)), 0.0005);
	float line = 1.0 - smoothstep(0.012, 0.012 + fw * 1.5, dj);
	float lip = (1.0 - smoothstep(0.03, 0.03 + fw * 2.0, dj)) * (1.0 - line);
	float lod = clamp(1.0 - fw * 14.0, 0.0, 1.0);
	c *= 1.0 - line * joint_dark * lod;
	c *= 1.0 + lip * 0.14 * lod;
	// taladros de encofrado
	if (!flatf && holes > 0.0) {
		vec2 h = abs(f - 0.5) * ps - (ps * 0.5 - 0.2);
		float hole = 1.0 - smoothstep(0.022, 0.022 + fw * 1.5, length(h));
		c *= 1.0 - hole * 0.6 * holes * lod;
	}
	float grime = vnoise(uv * 1.3 + 5.0) * vnoise(uv * 3.1);
	c *= 1.0 - smoothstep(0.35, 0.75, grime) * 0.22;
	if (!flatf) {
		float streak = smoothstep(0.62, 0.95, vnoise(vec2((n.x > n.z ? wpos.z : wpos.x) * 2.6, wpos.y * 0.18)));
		c *= 1.0 - streak * 0.2;
		c *= mix(0.8, 1.0, smoothstep(0.0, 0.7, wpos.y));
	}
	vec2 tuv = uv * tex_scale;
	vec3 t = mix(texture(tex, tuv).rgb, texture(tex, tuv.yx * 0.37 + 0.31).rgb, 0.35);
	float lum = dot(t, vec3(0.333)) / max(dot(tex_avg, vec3(0.333)), 0.02);
	c *= mix(1.0, clamp(lum, 0.45, 1.6), tex_strength);
	vec2 gt = grietas(wpos, wnorm, length(VERTEX));
	c = mix(c, c * 1.3 + vec3(0.02), gt.y * 0.4);
	c *= 1.0 - 0.8 * gt.x;
	ALBEDO = c * COLOR.rgb;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.35;
}
