shader_type spatial;
#include "res://shaders/grietas.gdshaderinc"
// Piedra de las Ruinas Olvidadas (ORIGINS): sillares de arenisca con junta hundida y canto gastado,
// losas de suelo, piedra lisa tallada y frisos con glifos de los Trazadores. Sin UV: coordenadas de
// mundo (o de la pieza, en las que se mueven). Una sola textura de grano: barato en móvil.
//   kind 0 sillares · 1 piedra lisa · 2 friso de glifos · 3 revoco rojo desconchado sobre sillar

uniform int kind = 0;
uniform vec4 albedo : source_color = vec4(0.8, 0.64, 0.43, 1.0);
uniform vec4 albedo2 : source_color = vec4(0.62, 0.46, 0.3, 1.0);
uniform vec4 paint : source_color = vec4(0.62, 0.2, 0.13, 1.0);
uniform vec4 glow : source_color = vec4(0.2, 0.75, 1.0, 1.0);
uniform float glow_e = 0.0;
uniform float course_h = 0.6;          // alto de la hilada
uniform float moss = 0.25;             // verde en las caras de arriba y al pie
uniform float roughness_value = 0.92;
uniform float metallic_value = 0.0;
uniform float local_space = 0.0;
uniform float viejo = 0.0;              // siglos encima: churretes, manchas y picado
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tex_avg = vec3(0.5);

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
	wpos = mix((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, VERTEX, local_space);
	wnorm = normalize(mix((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz, NORMAL, local_space));
}

float box2(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return max(d.x, d.y);
}

// Glifo: marco, trazos y puntos elegidos por la celda (0 fuera, 1 dentro)
float glyph(vec2 f, float h) {
	vec2 p = f - 0.5;
	float g = max(box2(p, vec2(0.38)), -box2(p, vec2(0.31)));
	if (h < 0.25) {
		g = min(g, abs(length(p) - 0.17) - 0.035);
		g = min(g, length(p) - 0.05);
	} else if (h < 0.5) {
		g = min(g, box2(p - vec2(0.0, 0.1), vec2(0.2, 0.035)));
		g = min(g, box2(p + vec2(0.08, 0.07), vec2(0.035, 0.13)));
	} else if (h < 0.75) {
		g = min(g, abs(p.x) + abs(p.y) - 0.2);
		g = max(g, -(abs(p.x) + abs(p.y) - 0.11));
	} else {
		g = min(g, max(abs(p.y - abs(p.x) * 0.9 + 0.06) - 0.045, abs(p.x) - 0.2));
		g = min(g, max(abs(p.y - abs(p.x) * 0.9 - 0.1) - 0.045, abs(p.x) - 0.2));
	}
	return 1.0 - smoothstep(-0.012, 0.018, g);
}

void fragment() {
	vec3 n = abs(wnorm);
	bool topf = n.y > 0.7;
	vec2 uv = topf ? wpos.xz : (n.x > n.z ? wpos.zy : wpos.xy);
	float fw = max(max(fwidth(uv.x), fwidth(uv.y)), 0.0005);
	float lod = clamp(1.3 - fw * 11.0, 0.0, 1.0);
	float big = vnoise(uv * 0.35 + 3.0);
	float fine = vnoise(uv * 2.3);
	vec3 c = mix(albedo.rgb, albedo2.rgb, big * 0.55 + fine * 0.2);
	vec2 bump = vec2(0.0);
	float em = 0.0;
	if (kind == 0 || kind == 3) {
		// sillares: hiladas de alto fijo, largo distinto en cada una y tono propio por pieza
		float ch = topf ? 1.4 : course_h;
		float row = floor(uv.y / ch);
		float rh = hash21(vec2(row, 5.0));
		float bw = ch * mix(1.5, 2.6, rh);
		float x = uv.x / bw + rh * 7.0;
		float col = floor(x);
		float id = hash21(vec2(col, row));
		vec2 f = vec2(fract(x), fract(uv.y / ch));
		vec2 e = min(f, 1.0 - f) * vec2(bw, ch);
		float wob = (fine - 0.5) * 0.03;
		float d = min(e.x, e.y) + wob;
		c *= 0.82 + 0.3 * id;
		c = mix(c, albedo2.rgb, step(0.85, id) * 0.4);
		float line = 1.0 - smoothstep(0.012, 0.03 + fw, d);
		float edge = (1.0 - smoothstep(0.03, 0.09 + fw, d)) * lod;
		c *= 1.0 - line * 0.6 * lod;
		c *= 1.0 + edge * (1.0 - line) * 0.13;
		vec2 s = vec2(f.x < 0.5 ? -1.0 : 1.0, f.y < 0.5 ? -1.0 : 1.0);
		bump = (e.x < e.y ? vec2(s.x, 0.0) : vec2(0.0, s.y)) * edge * 0.55;
		if (kind == 3) {
			float peel = smoothstep(0.42, 0.5, vnoise(uv * 0.55 + 9.0) * 0.65 + fine * 0.35);
			vec3 pr = paint.rgb * (0.78 + 0.35 * big);
			c = mix(pr, c, topf ? 0.8 : peel);
			bump *= mix(0.25, 1.0, peel);
		}
	} else if (kind == 2) {
		// friso: una fila de glifos hundidos por metro
		vec2 q = uv * 1.0;
		vec2 cell = floor(q);
		float g = glyph(fract(q), hash21(cell + 2.0)) * lod;
		c *= 1.0 - g * 0.5;
		float pulse = 0.75 + 0.25 * sin(TIME * 1.6 + cell.x * 0.7);
		em = g * glow_e * pulse;
	}
	// desgaste: churretes, picado y grietas
	if (!topf) {
		float streak = smoothstep(0.6, 0.95, vnoise(vec2(uv.x * 2.2, uv.y * 0.16)));
		c *= 1.0 - streak * 0.2;
	}
	float pit = smoothstep(0.72, 0.9, vnoise(uv * 5.0));
	c *= 1.0 - pit * 0.13 * lod;
	// arriba se posa arena clara; el musgo crece en manchas
	if (topf) {
		c = mix(c, vec3(0.86, 0.72, 0.5), smoothstep(0.45, 0.85, big) * 0.4);
	}
	float ms = smoothstep(0.55, 0.8, vnoise(uv * 0.8 + 21.0) * 0.7 + fine * 0.35) * moss * (topf ? 1.0 : 0.5);
	c = mix(c, vec3(0.3, 0.36, 0.14) * (0.7 + 0.6 * fine), ms);
	vec3 t = mix(texture(tex, uv * 0.28).rgb, texture(tex, uv.yx * 0.11 + 0.31).rgb, 0.4);
	float lum = dot(t, vec3(0.333)) / max(dot(tex_avg, vec3(0.333)), 0.02);
	c *= mix(1.0, clamp(lum, 0.5, 1.5), 0.7);
	if (lod > 0.02 && kind != 1) {
		vec3 tx = topf ? vec3(1.0, 0.0, 0.0) : (n.x > n.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0));
		vec3 ty = topf ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
		vec3 dn = tx * bump.x + ty * bump.y;
		vec3 dw = local_space > 0.5 ? (MODEL_MATRIX * vec4(dn, 0.0)).xyz : dn;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(dw, 0.0)).xyz);
	}
	if (viejo > 0.0) {
		// vnoise a gran escala: manchas anchas y suaves, nada de moteado
		float cae = topf ? 0.0 : vnoise(vec2((wpos.x + wpos.z) * 3.1, wpos.y * 0.45));
		float man = vnoise(uv * 1.3 + 9.0) * 0.7 + vnoise(uv * 3.1) * 0.3;
		c *= mix(vec3(1.0), vec3(0.62, 0.54, 0.46), smoothstep(0.3, 0.9, man * 0.65 + cae * 0.45));
		c *= 0.94 + 0.12 * vnoise(uv * 14.0) * lod;
	}
	vec2 gt = grietas(wpos, wnorm, length(VERTEX));
	c = mix(c, c * 1.3 + vec3(0.02), gt.y * 0.4);
	c *= 1.0 - 0.8 * gt.x;
	ALBEDO = c * mix(0.72, 1.0, COLOR.r);
	EMISSION = glow.rgb * em;
	ROUGHNESS = clamp(roughness_value * (0.88 + 0.2 * fine), 0.05, 1.0);
	METALLIC = metallic_value;
	SPECULAR = 0.3;
}
