shader_type spatial;
// Terreno natural de la isla (costa, prados, colinas y fondo marino). Color de vértice:
//   R = arena (playas y dunas) · G = roca (acantilados, cabos, laderas empinadas)
// Hierba en el resto. Bajo el agua se oscurece y azulea con la profundidad. Proyección por
// coordenadas de mundo y ruido barato (sin texturas): apto para Compatibility y móvil.

uniform vec4 grass_a : source_color = vec4(0.36, 0.47, 0.22, 1.0);
uniform vec4 grass_b : source_color = vec4(0.52, 0.55, 0.30, 1.0);
uniform vec4 sand_a : source_color = vec4(0.86, 0.78, 0.60, 1.0);
uniform vec4 sand_b : source_color = vec4(0.74, 0.66, 0.50, 1.0);
uniform vec4 rock_a : source_color = vec4(0.47, 0.44, 0.40, 1.0);
uniform vec4 rock_b : source_color = vec4(0.62, 0.58, 0.52, 1.0);
// Texturas de color (assets/textures/world): briznas de césped, arena con ondas, roca con grietas
// y tierra. Dos escalas giradas por material para que no se note la repetición.
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float use_tex = 0.0;
uniform vec4 seabed : source_color = vec4(0.30, 0.42, 0.42, 1.0);

varying vec3 wpos;
varying vec3 wnorm;
varying vec2 mixw;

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

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.13 + 7.1) * 0.3 + vnoise(p * 4.7 + 3.3) * 0.15;
}

vec3 tex2(sampler2D t, vec2 p, float k) {
	vec2 q = p * k;
	vec2 q2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * q * 0.29 + vec2(0.31, 0.67);
	return mix(texture(t, q).rgb, texture(t, q2).rgb, 0.4);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	mixw = COLOR.rg;
}

void fragment() {
	vec2 p = wpos.xz;
	float n1 = fbm(p * 0.08);
	float n2 = vnoise(p * 1.7);
	vec3 grass = mix(grass_a.rgb, grass_b.rgb, n1) * (0.9 + 0.1 * n2);
	vec3 sand = mix(sand_a.rgb, sand_b.rgb, fbm(p * 0.21)) * (0.94 + 0.06 * n2);
	// Roca: estratos horizontales y grano
	float strata = sin(wpos.y * 2.3 + fbm(p * 0.3) * 4.0) * 0.5 + 0.5;
	vec3 rock = mix(rock_a.rgb, rock_b.rgb, strata * 0.6 + n1 * 0.4) * (0.88 + 0.12 * n2);
	if (use_tex > 0.5) {
		// Las texturas mandan; los colores de los uniformes quedan como variación de gran escala
		vec3 tg = tex2(grass_tex, p, 0.32);
		vec3 td = tex2(dirt_tex, p, 0.35);
		float patchy = smoothstep(0.62, 0.8, fbm(p * 0.03 + 11.0));
		grass = mix(tg, td, patchy * 0.55) * mix(vec3(1.0), grass / vec3(0.44, 0.51, 0.26), 0.35);
		sand = tex2(sand_tex, p, 0.3);
		// Roca: proyección según la cara (no se estira en las laderas)
		vec3 an = abs(wnorm);
		vec3 rx = tex2(rock_tex, wpos.zy, 0.2);
		vec3 rz = tex2(rock_tex, wpos.xy, 0.2);
		vec3 ry = tex2(rock_tex, p, 0.2);
		vec3 w = pow(an, vec3(4.0));
		w /= (w.x + w.y + w.z);
		rock = (rx * w.x + ry * w.y + rz * w.z) * (0.92 + 0.16 * strata);
	}
	float slope = 1.0 - clamp(wnorm.y, 0.0, 1.0);
	float r = clamp(mixw.g + smoothstep(0.35, 0.6, slope), 0.0, 1.0);
	// Borde de arena irregular (no una línea recta)
	float s = clamp(mixw.r + (n1 - 0.5) * 0.5, 0.0, 1.0);
	s = smoothstep(0.35, 0.65, s);
	vec3 c = mix(grass, sand, s);
	c = mix(c, rock, smoothstep(0.3, 0.7, r));
	// Orilla mojada y fondo marino
	float wet = smoothstep(-0.2, -0.65, wpos.y);
	c *= 1.0 - wet * 0.25;
	float under = smoothstep(-0.6, -6.0, wpos.y);
	c = mix(c, seabed.rgb * (0.8 + 0.4 * n1), under * 0.75);
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.6, wet);
	METALLIC = 0.0;
}
