shader_type spatial;
#include "luces.gdshaderinc"
// Mobiliario de color liso con la luz de la calle y algo de brillo de lluvia
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); v_sol = sol_fijo > 0.5 ? sol_en(wp, wn * 0.2).x : 1.0; }
void fragment() { vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)); float m = clamp(wn.y, 0.0, 1.0); ALBEDO = c * (1.0 - 0.25 * m); ROUGHNESS = mix(0.65, 0.5, m); SPECULAR = 0.5; EMISSION = c * farolas(wp, wn * 0.3); 	v_f0 = 0.16 * SPECULAR * SPECULAR;
}
