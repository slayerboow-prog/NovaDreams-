// Manos y antebrazos: piel de piedra viva, dorada por dentro, con venas de energía hacia los dedos.
#include "res://shaders/vor/comun.gdshaderinc"
#ifdef NACE
uniform sampler2D fondo : hint_screen_texture, repeat_disable, filter_linear;
#endif
uniform vec3 palma = vec3(0.0);          // centro de la palma, de donde sale la luz
uniform vec3 muneca = vec3(0.0);
uniform vec3 codo = vec3(0.0);
varying vec3 p; varying vec3 n; varying vec3 ojo; varying float dentro;
void vertex() {
	dentro = dot(VERTEX - muneca, normalize(codo - muneca));
	p = VERTEX; n = NORMAL; ojo = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; }
vec3 tri(vec3 q, vec3 w, float e) { return texture(hebras, q.zy * e).rgb * w.x + texture(hebras, q.xz * e).rgb * w.y + texture(hebras, q.xy * e).rgb * w.z; }
void fragment() {
	vec3 N = normalize(n); vec3 w = pow(abs(N), vec3(4.0)); w /= w.x + w.y + w.z;
	float r = tri(p, w, 0.11).b;
	vec3 fino = tri(p + 3.0, w, 0.42);
	// poros y arrugas: relieve a partir del ruido
	float px = length(fwidth(p)); float al = r * 0.9 + fino.b * 0.22 * smoothstep(0.35, 0.05, px) + tri(p, w, 1.3).b * 0.05 * smoothstep(0.12, 0.02, px);
	vec3 dx = dFdx(p), dy = dFdy(p); float hx = dFdx(al), hy = dFdy(al);
	vec3 g = cross(dy, N) * hx + cross(N, dx) * hy; float det = dot(dx, cross(dy, N));
	N = normalize(N - sign(det) * g / max(abs(det), 1e-6) * 0.13);
	vec3 V = normalize(ojo - p); float nv = clamp(dot(N, V), 0.0, 1.0);
	vec3 piel = mix(vec3(0.60, 0.485, 0.385), vec3(0.74, 0.63, 0.52), smoothstep(0.25, 0.8, r * 0.35 + fino.b * 0.65));
	vec3 Lp = palma - p; float dp = length(Lp);
	float luzp = clamp(dot(N, Lp / dp) * 0.65 + 0.35, 0.0, 1.0) / (1.0 + dp * dp / 110.0);
	vec3 Ln = NUCLEO - p; float luzn = clamp(dot(N, normalize(Ln)) * 0.7 + 0.3, 0.0, 1.0);
	vec3 L = CREMA * luzp * 2.1 + mix(ORO, CREMA, 0.4) * luzn * 1.05 + vec3(0.15, 0.19, 0.42) * clamp(N.y * 0.5 + 0.35, 0.0, 1.0) * 0.9 + mix(ORO, CREMA, 0.5) * (0.34 + 0.30 * clamp(-N.y, 0.0, 1.0));
	vec3 c = piel * L * (0.90 + 0.10 * smoothstep(0.25, 0.6, r));
	vec3 H = normalize(normalize(Lp) + V); c += CREMA * pow(clamp(dot(N, H), 0.0, 1.0), 38.0) * 0.22 * luzp * 2.0;
	// venas: hebras a lo largo del brazo, con un pulso que llega a la yema
	vec3 a = texture(hebras, vec2(UV.x * 1.0, UV.y * 0.42 - reloj * 0.004)).rgb;
	vec3 a2 = texture(hebras, vec2(UV.x * 2.0 + 0.4, UV.y * 0.7)).rgb;
	float pul = 0.30 + 1.0 * pow(texture(hebras, vec2(UV.x * 0.15, UV.y * 0.25 - reloj * 0.05)).g, 2.5);
	c += ORO * (smoothstep(0.90, 1.0, a.r) * 0.55 + smoothstep(0.95, 1.0, a2.r) * 0.25) * pul * energia * (0.35 + 0.65 * (1.0 - nv));
	float f = pow(1.0 - nv, 2.6);
	c += mix(ORO, CREMA, f) * f * (0.85 + 0.6 * a.g) * energia;
	c *= 1.0 - smoothstep(6.0, 14.0, dentro) * 0.90;        // sombra de la manga
#ifdef NACE
	// surge entera de la oscuridad: primero la silueta, después la luz, del codo a las yemas. Nunca se recorta.
	float k = clamp((28.0 - dentro) / 56.0, 0.0, 1.0);
	c = mix(c * 0.05, c, smoothstep(0.35, 1.0, forma * 1.5 - k * 0.5));
	c = mix(texture(fondo, SCREEN_UV).rgb, c, smoothstep(0.0, 0.55, forma * 1.35 - k * 0.35));
#endif
	ALBEDO = c;
}
