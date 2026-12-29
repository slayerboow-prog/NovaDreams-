shader_type spatial;
#include "luces.gdshaderinc"
// Trencadís: azulejo roto en pedazos irregulares con junta clara. COLOR tiñe la familia de color
varying vec3 p; varying vec3 wp; varying vec3 wn; varying vec3 q;
vec3 h3(vec3 x) { return fract(sin(vec3(dot(x, vec3(127.1, 311.7, 74.7)), dot(x, vec3(269.5, 183.3, 246.1)), dot(x, vec3(113.5, 271.9, 124.6)))) * 43758.5); }
void vertex() { p = VERTEX * 9.0; q = COLOR.rgb; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec3 b = floor(p); float d1 = 9.0; float d2 = 9.0; vec3 id = vec3(0.0);
	for (int x = -1; x <= 1; x++) { for (int y = -1; y <= 1; y++) { for (int z = -1; z <= 1; z++) { vec3 g = b + vec3(float(x), float(y), float(z)); float d = length(g + h3(g) - p); if (d < d1) { d2 = d1; d1 = d; id = g; } else if (d < d2) { d2 = d; } } } }
	vec3 r = h3(id + 7.0); vec3 c = r.x < 0.34 ? vec3(0.03, 0.16, 0.42) : r.x < 0.58 ? vec3(0.05, 0.34, 0.32) : r.x < 0.74 ? vec3(0.62, 0.38, 0.03) : r.x < 0.86 ? vec3(0.50, 0.09, 0.03) : vec3(0.70, 0.68, 0.60); c = mix(c, c * q * 1.6, step(q.g, 0.98)); c *= 0.75 + 0.5 * r.y;
	float j = smoothstep(0.03, 0.09, d2 - d1); ALBEDO = mix(vec3(0.42, 0.40, 0.36), c, j); ROUGHNESS = mix(0.9, 0.16, j); SPECULAR = 0.6; NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((r - 0.5) * 0.22 * j, 0.0)).xyz); EMISSION = ALBEDO * farolas(wp, wn);
}
