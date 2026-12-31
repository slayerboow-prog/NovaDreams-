shader_type spatial;

#include "luces.gdshaderinc"
// Pared y techo de los pisos abiertos: arrimadero, moldura, papel gastado y lámparas de techo. COLOR.a = cota de la planta baja
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.4)) * 0.75; float h = fract((wp.y - (COLOR.a * cota.y + cota.x)) / 3.2) * 3.2; float u = abs(wn.x) > abs(wn.z) ? wp.z : wp.x;
	float n1 = texture(ruido, wp.xz * 0.11 + wp.y * 0.07).r; float n2 = texture(ruido, vec2(u, wp.y) * 0.43).g;
	if (abs(wn.y) < 0.5) {
		float rom = 1.0 - smoothstep(0.03, 0.05, abs(length(fract(vec2(u, h) / vec2(0.34, 0.42)) - 0.5) - 0.24)); c *= 1.0 - 0.18 * rom;
		if (h < 1.05) { c = vec3(0.115, 0.060, 0.030) * (0.8 + 0.4 * n2); c *= 1.0 - 0.45 * smoothstep(0.46, 0.49, abs(fract(u / 0.62) - 0.5)); }
		c = mix(c, vec3(0.16, 0.085, 0.04), step(abs(h - 1.08), 0.045)); c *= 1.0 - 0.6 * step(h, 0.12); c = mix(c, vec3(0.42, 0.38, 0.32), step(2.78, h)); c *= mix(0.55, 1.0, smoothstep(0.0, 0.5, h));
	} else { c = vec3(0.40, 0.35, 0.28) * (1.0 - 0.6 * step(0.42, abs(fract(wp.x / 1.1) - 0.5))); }
	c *= 0.70 + 0.55 * n1; vec2 g = (fract(wp.xz / 4.2) - 0.5) * 4.2; float dy = abs(wn.y) < 0.5 ? h - 2.3 : 0.6; float l = 1.0 / (0.45 + (dot(g, g) + dy * dy) * 0.42);
	ALBEDO = c; ROUGHNESS = 0.75; SPECULAR = 0.25; EMISSION = c * vec3(1.0, 0.66, 0.36) * (0.28 + 1.15 * l);
}
