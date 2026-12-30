shader_type spatial;
render_mode ambient_light_disabled;
#include "luces.gdshaderinc"
#include "reflejo.gdshaderinc"
// Piloto trasero. UV.x 0..1 = de la junta hacia la aleta; 2..3 = la pieza del portón, hacia dentro. UV.y = altura
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
float bulbo(vec2 p, vec2 c, float r) { return exp(-dot((p - c) * vec2(1.9, 1.0), (p - c) * vec2(1.9, 1.0)) / (r * r)); }
void fragment() {
	vec3 n = normalize(wn); vec3 v = normalize(CAMERA_POSITION_WORLD - wp); float nv = clamp(dot(n, v), 0.0, 1.0);
	float porton = step(1.5, UV.x); vec2 p = vec2(UV.x - porton * 2.0, UV.y);
	// el reflector está hundido: se mira con paralaje
	vec2 par = vec2(dot(v, normalize(cross(vec3(0.0, 1.0, 0.0), n) + 1e-4)), v.y) / max(nv, 0.35) * 0.10; vec2 h = p - par * vec2(0.5, 1.0);
	float pris = 0.72 + 0.28 * sin(h.x * 170.0) * sin(h.y * 95.0); float raya = 0.82 + 0.18 * sin(h.y * 150.0);
	vec3 rojo = vec3(0.55, 0.008, 0.010); vec3 c;
	float br = bulbo(h, vec2(0.30, 0.66), 0.23) + bulbo(h, vec2(0.68, 0.64), 0.21);
	c = rojo * (0.42 * pris + 1.25 * br * (0.7 + 0.3 * pris));
	float franja = smoothstep(0.335, 0.350, p.y) * (1.0 - smoothstep(0.415, 0.430, p.y)); c = mix(c, rojo * 0.62 * raya, franja);
	float baja = 1.0 - smoothstep(0.325, 0.340, p.y);
	vec3 ahum = vec3(0.115, 0.012, 0.006) * raya + vec3(0.26, 0.055, 0.008) * bulbo(h, vec2(0.62, 0.18), 0.20); c = mix(c, ahum, baja);
	float marcha = step(0.05, p.x) * step(p.x, 0.30) * step(0.10, p.y) * step(p.y, 0.255); c = mix(c, vec3(0.20, 0.17, 0.165) * (0.6 + 0.4 * sin(h.x * 210.0)), marcha);
	float bor = min(min(p.y, 1.0 - p.y) * 2.2, min(p.x, 1.0 - p.x) * 3.2); c = mix(rojo * 0.30, c, mix(smoothstep(0.02, 0.09, bor), 1.0, porton));
	vec3 g = rojo * (0.40 * pris + 1.1 * bulbo(h, vec2(0.45, 0.72), 0.24)); g = mix(g, rojo * 0.35 * raya, smoothstep(0.20, 0.08, p.x)); c = mix(c, g, porton);
	float fr = 0.045 + 0.955 * pow(1.0 - nv, 5.0); vec3 li = farolas(wp, n * 0.4);
	ALBEDO = c * 0.7; ROUGHNESS = 0.12; SPECULAR = 0.6; EMISSION = c * aire * 0.95 + c * li + entorno(reflect(-v, n), 0.8) * fr;
}
