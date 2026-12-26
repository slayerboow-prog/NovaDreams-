shader_type spatial;
render_mode unshaded, cull_disabled;
// Anillos: metal de oro viejo con luz propia y destellos que recorren la circunferencia.
#include "res://shaders/vor/comun.gdshaderinc"
uniform float brillo = 1.0;
uniform float fase = 0.0;
varying vec3 n; varying vec3 vv;
void vertex() { n = normalize(MODEL_NORMAL_MATRIX * NORMAL); vv = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = fract(UV.x + fase);
	if (a > forma * 1.02) { discard; }
	float nv = abs(dot(normalize(n), normalize(vv)));
	float des = pow(0.5 + 0.5 * cos(6.28318 * (UV.x * 2.0 - reloj * 0.05 + UV.y * 2.0)), 10.0) + 0.6 * pow(0.5 + 0.5 * cos(6.28318 * (UV.x * 3.0 + reloj * 0.037)), 24.0);
	float r = texture(hebras, vec2(UV.x * 9.0, UV.y * 7.0)).b;
	vec3 c = mix(vec3(0.52, 0.27, 0.075), vec3(1.0, 0.68, 0.30), nv * 0.7 + r * 0.3) * (0.55 + 0.75 * nv);
	c += CREMA * des * 0.95;
	c += CREMA * smoothstep(0.035, 0.0, abs(a - forma)) * step(forma, 0.995) * 3.0;
	ALBEDO = c * brillo * (0.55 + 0.45 * energia);
}
