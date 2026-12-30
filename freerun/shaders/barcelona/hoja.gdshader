shader_type spatial;
render_mode cull_disabled;
#include "luces.gdshaderinc"
varying vec3 li;
uniform sampler2D ta : source_color, filter_linear_mipmap;
varying float luz;
varying float alto;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float t = TIME * 1.1 + w.x * 0.25 + w.z * 0.2;
	float k = smoothstep(1.2, 6.0, VERTEX.y);
	VERTEX.x += (sin(t) * 0.10 + sin(t * 3.7 + w.y * 2.0) * 0.035) * k; VERTEX.z += cos(t * 0.83) * 0.08 * k; VERTEX.y += sin(t * 4.3 + w.x * 3.0) * 0.02 * k;
	li = farolas(w, vec3(0.0, 1.0, 0.0));
	alto = VERTEX.y;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.5));
}
void fragment() {
	vec4 c = texture(ta, UV); if (c.a < 0.5) { discard; }
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float som = mix(0.42, 1.0, smoothstep(0.25, 0.85, fract(alto * 0.31 + c.g * 0.6)) * 0.35 + 0.65 * smoothstep(2.6, 7.4, alto));      // la copa es más oscura por dentro y por abajo
	ALBEDO = c.rgb * vec3(0.66, 0.76, 0.56) * COLOR.rgb * som; AO = som; AO_LIGHT_AFFECT = 0.3; EMISSION = ALBEDO * (vec3(0.03, 0.035, 0.012) + li * 1.1); ROUGHNESS = 0.9; SPECULAR = 0.08;
}
