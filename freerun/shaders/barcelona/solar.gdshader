shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "reflejo.gdshaderinc"
// Placas fotovoltaicas: células azul noche, hilos claros y marco de aluminio, con el cielo reflejado
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
float hilo(vec2 p, float g) { vec2 w = fwidth(p) * 0.75 + g; vec2 f = abs(fract(p) - 0.5); vec2 l = smoothstep(0.5 - w, vec2(0.5), f); return max(l.x, l.y) * clamp(1.0 - max(fwidth(p.x), fwidth(p.y)) * 1.4, 0.0, 1.0); }
void fragment() {
	vec3 n = normalize(wn); vec3 v = normalize(CAMERA_POSITION_WORLD - wp); if (dot(n, v) < 0.0) { n = -n; }
	vec2 p = vec2(wp.x, wp.z / max(abs(n.y), 0.4)); float marco = hilo(p / vec2(1.70, 1.02), 0.020); float cel = hilo(p / 0.17, 0.035); float vv = fract(sin(dot(floor(p / 0.17), vec2(12.9, 78.2))) * 43758.5);
	vec3 c = mix(vec3(0.012, 0.022, 0.065), vec3(0.018, 0.034, 0.095), vv); c = mix(c, vec3(0.30, 0.32, 0.36), cel * 0.35); c = mix(c, vec3(0.52, 0.53, 0.55), marco);
	float fr = 0.05 + 0.95 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0); ALBEDO = c; ROUGHNESS = 0.18; SPECULAR = 0.6; EMISSION = c * aire * 0.8 + entorno(reflect(-v, n), 1.0) * fr;
}
