shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "luces.gdshaderinc"
#include "reflejo.gdshaderinc"
// Todo lo que no es chapa: el índice (UV.x * 16) elige el material, así cada coche son pocas llamadas de dibujo
varying vec3 wp; varying vec3 wn; varying flat int k;
const vec4 C[15] = vec4[15](vec4(0.020, 0.020, 0.021, 0.90), vec4(0.72, 0.72, 0.73, 0.08), vec4(0.010, 0.010, 0.011, 0.12), vec4(0.50, 0.51, 0.53, 0.26), vec4(0.030, 0.030, 0.033, 0.90), vec4(0.80, 0.80, 0.77, 0.45), vec4(0.01, 0.06, 0.42, 0.45),
	vec4(0.42, 0.44, 0.46, 0.18), vec4(0.90, 0.24, 0.01, 0.20), vec4(0.30, 0.01, 0.01, 0.5), vec4(0.22, 0.22, 0.23, 0.35), vec4(0.30, 0.33, 0.36, 0.03), vec4(0.008, 0.008, 0.009, 0.80), vec4(0.45, 0.01, 0.01, 0.15), vec4(0.60, 0.61, 0.62, 0.42));
const float M[15] = float[15](0.0, 1.0, 0.0, 0.85, 0.0, 0.0, 0.0, 0.95, 0.0, 0.0, 0.8, 0.35, 0.0, 0.0, 0.45);
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); k = int(UV.x * 16.0); }
void fragment() {
	vec3 n = normalize(wn); vec3 v = normalize(CAMERA_POSITION_WORLD - wp); if (dot(n, v) < 0.0) { n = -n; }
	float nv = clamp(dot(n, v), 0.20, 1.0); vec4 q = C[k]; float m = M[k]; vec3 e = entorno(reflect(-v, n), q.a * 7.0);
	vec3 li = farolas(wp, n * 0.4); vec3 f0 = mix(vec3(0.04), q.rgb, m); vec3 fr = f0 + (1.0 - f0) * pow(1.0 - nv, 5.0) * (1.0 - q.a);
	ALBEDO = q.rgb * (1.0 - m * 0.8); ROUGHNESS = max(q.a, 0.12); METALLIC = 0.0; SPECULAR = 0.5 * (1.0 - q.a);
	EMISSION = q.rgb * (1.0 - m) * aire * mix(0.30, 0.95, n.y * 0.5 + 0.5) * 0.9 + e * fr + li * q.rgb * 0.8;
	if (k == 8) { EMISSION += vec3(0.16, 0.035, 0.0) + q.rgb * 0.25 * (0.5 + 0.5 * sin(wp.y * 900.0)); }
	EMISSION = clamp(EMISSION, vec3(0.0), vec3(6.0));      // en los bordes suavizados las variables se salen de la pieza: sin esto, puntos blancos
}
