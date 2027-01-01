shader_type spatial;
render_mode cull_disabled;
#include "luces.gdshaderinc"
varying vec3 li;
uniform float viveza = 1.0;      // cuánto brilla la hoja a contraluz
uniform float tono = 1.0;
uniform sampler2D ta : source_color, filter_linear_mipmap;
varying float luz;
varying float alto;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float t = TIME * 1.1 + w.x * 0.25 + w.z * 0.2;
	float k = smoothstep(1.2, 6.0, VERTEX.y);
	VERTEX.x += (sin(t) * 0.10 + sin(t * 3.7 + w.y * 2.0) * 0.035) * k; VERTEX.z += cos(t * 0.83) * 0.08 * k; VERTEX.y += sin(t * 4.3 + w.x * 3.0) * 0.02 * k;
	li = farolas(w, vec3(0.0, 1.0, 0.0));
	alto = VERTEX.y;
	v_sol = sol_fijo > 0.5 ? max(sol_en(w, vec3(0.0)).x, 0.0) : 1.0;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.5));
}
void fragment() {
	vec4 c = texture(ta, UV); if (c.a < 0.5) { discard; }
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	float som = mix(0.62, 1.0, smoothstep(0.25, 0.85, fract(alto * 0.31 + c.g * 0.6)) * 0.35 + 0.65 * smoothstep(2.6, 7.4, alto));      // la copa es más oscura por dentro y por abajo
	ALBEDO = tono * c.rgb * mix(vec3(1.0), vec3(0.74, 0.84, 0.58), viveza) * COLOR.rgb * mix(0.58, 1.0, som); AO = mix(0.75, 1.0, som); AO_LIGHT_AFFECT = 0.3;
	// la hoja deja pasar la luz: a contraluz no es negra
	EMISSION = ALBEDO * (vec3(0.30, 0.36, 0.17) * mix(0.70, 1.0, v_sol) + vec3(0.55, 0.95, 0.16) * 0.13 * v_sol * som * viveza + li * 1.1); ROUGHNESS = 0.9; SPECULAR = 0.08;
	v_f0 = 0.16 * SPECULAR * SPECULAR;
}
