shader_type spatial;
render_mode cull_back, ambient_light_disabled, depth_draw_never;
#include "reflejo.gdshaderinc"
// UV.x: 0 = lunas tintadas, 1 = tulipa transparente de los faros
varying vec3 wp; varying vec3 wn; varying float t;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); t = UV.x; }
void fragment() {
	vec3 n = normalize(wn); vec3 v = normalize(CAMERA_POSITION_WORLD - wp); float nv = clamp(dot(n, v), 0.20, 1.0);
	float fr = 0.05 + 0.95 * pow(1.0 - nv, 5.0); vec3 e = entorno(reflect(-v, n), 0.5);
	float tinte = mix(0.62, 0.05, t); float a = clamp(tinte + fr * 1.1, 0.0, 1.0);
	ALBEDO = vec3(0.0); ROUGHNESS = 0.05; SPECULAR = 0.5; ALPHA = a;
	EMISSION = (vec3(0.010, 0.014, 0.013) * tinte + e * fr * 1.1) / a;
	EMISSION = clamp(EMISSION, vec3(0.0), vec3(6.0));      // en los bordes suavizados las variables se salen de la pieza: sin esto, puntos blancos
}
