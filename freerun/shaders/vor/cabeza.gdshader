shader_type spatial;
render_mode unshaded;
// Cabeza sin rostro: un hueco oscuro y pulido. Solo se lee por la luz que le resbala por el borde.
#include "res://shaders/vor/comun.gdshaderinc"
varying vec3 p; varying vec3 n; varying vec3 ojo;
void vertex() { VERTEX += ola(VERTEX); p = VERTEX; n = NORMAL; ojo = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; }
void fragment() {
	vec3 b = texture(hebras, vec2(UV.x * 3.0, UV.y * 0.4 - reloj * 0.008)).rgb;
	if (forma * 1.25 < b.b * 0.5 + 0.25 + 0.5 * abs(UV.y - 0.5)) { discard; }
	vec3 N = normalize(n), V = normalize(ojo - p); float nv = clamp(dot(N, V), 0.0, 1.0);
	vec3 c = vec3(0.006, 0.005, 0.008);
	vec3 R = reflect(-V, N);
	c += vec3(0.05, 0.036, 0.024) * smoothstep(0.35, 0.95, R.y * 0.55 - R.z * 0.05 + 0.3) * 0.7;       // reflejo de la corona
	c += ORO * pow(clamp(dot(R, normalize(NUCLEO + vec3(0.0, 0.0, 9.0) - p)), 0.0, 1.0), 14.0) * 0.10 * energia;     // y del pecho
	c += mix(ORO, CREMA, 0.5) * pow(1.0 - nv, 4.0) * (0.5 + b.r) * 0.9 * energia;
	ALBEDO = c;
}
