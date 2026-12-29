shader_type spatial;
render_mode cull_disabled;
#include "luces.gdshaderinc"
varying vec3 li;
uniform sampler2D ta : source_color, filter_linear_mipmap;
varying float luz;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float t = TIME * 1.1 + w.x * 0.25 + w.z * 0.2;
	float k = smoothstep(1.2, 6.0, VERTEX.y);
	VERTEX.x += (sin(t) * 0.10 + sin(t * 3.7 + w.y * 2.0) * 0.035) * k; VERTEX.z += cos(t * 0.83) * 0.08 * k; VERTEX.y += sin(t * 4.3 + w.x * 3.0) * 0.02 * k;
	li = farolas(w, vec3(0.0, 1.0, 0.0));
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.75));
}
void fragment() {
	vec4 c = texture(ta, UV); if (c.a < 0.45) { discard; }
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = c.rgb * vec3(0.86, 0.92, 0.80) * COLOR.rgb; EMISSION = ALBEDO * (vec3(0.05, 0.055, 0.02) + li * 1.1); ROUGHNESS = 0.85; SPECULAR = 0.15;
}
