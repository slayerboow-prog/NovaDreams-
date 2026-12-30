shader_type spatial;

#include "luces.gdshaderinc"
// Escaparate: tienda con fondo, baldas, mostrador y lámparas, calculada por rayo
varying vec3 wp; varying vec3 wn; varying vec3 az;
float h2(vec2 p) { return fract(sin(dot(p, vec2(27.17, 91.7))) * 4373.7); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); az = COLOR.rgb; }
vec3 balda(vec2 f, float se) {
	float cls = mod(se, 4.0); vec2 g = vec2(f.x * (cls < 1.0 ? 3.0 : cls < 2.0 ? 9.0 : cls < 3.0 ? 4.0 : 14.0), f.y * (cls < 1.0 ? 1.7 : 2.4)); vec2 id = floor(g); vec2 u = fract(g); float r = h2(id + se); float al = 0.35 + 0.5 * r;
	float cl = mod(se, 4.0); vec3 co = cl < 1.0 ? mix(vec3(0.55, 0.30, 0.10), vec3(0.75, 0.55, 0.28), r) : cl < 2.0 ? mix(vec3(0.05, 0.16, 0.07), vec3(0.30, 0.05, 0.05), step(0.55, r)) + 0.12 * step(0.86, r) : cl < 3.0 ? vec3(0.72, 0.68, 0.60) * (0.5 + 0.5 * r) : 0.26 + 0.20 * cos(6.283 * (vec3(0.02, 0.18, 0.42) + r)); float ob = step(0.10, u.x) * step(u.x, 0.90) * step(1.0 - al, u.y) * step(u.y, 0.92);
	return mix(mix(vec3(0.20, 0.11, 0.05), co, ob * step(0.12, fract(r * 9.0))), vec3(0.36, 0.22, 0.11), step(0.92, u.y));
}
void fragment() {
	vec3 V = normalize(wp - CAMERA_POSITION_WORLD); vec3 T = normalize(cross(vec3(0.0, 1.0, 0.0), wn)); float sg = sign(dFdx(UV.x) * dot(dFdx(wp), T) + dFdy(UV.x) * dot(dFdy(wp), T)); float an = 3.2 * max(az.b, 0.4);
	vec3 r = vec3(dot(V, T) * sg, -V.y, max(-dot(V, wn), 0.05)); vec3 p = vec3((UV.x - 0.5) * an, UV.y * 2.3 + 0.35, 0.0); vec3 L = vec3(an + 0.9, 2.75, 4.2);
	vec3 k = vec3((sign(r.x) * L.x * 0.5 - p.x) / (abs(r.x) < 1e-4 ? 1e-4 : r.x), ((r.y > 0.0 ? L.y : 0.0) - p.y) / (abs(r.y) < 1e-4 ? 1e-4 : r.y), L.z / r.z); float s = min(k.x, min(k.y, k.z)); vec3 q = p + r * s; vec3 c; float se = floor(az.r * 40.0);
	if (s == k.y) { c = r.y > 0.0 ? mix(vec3(0.34, 0.30, 0.26), vec3(0.16, 0.12, 0.10), step(0.5, fract((floor(q.x * 2.2) + floor(q.z * 2.2)) * 0.5))) : vec3(0.42, 0.38, 0.32); }
	else if (s == k.z) { c = balda(vec2(q.x, q.y - 0.3), se); } else { c = balda(vec2(q.z, q.y - 0.3), se + 3.0) * 0.8; }
	float sm = (1.9 - p.z) / r.z; vec3 m = p + r * sm; if (sm < s && abs(m.x + 0.3) < an * 0.28 && m.y > 1.75) { c = mix(vec3(0.30, 0.15, 0.07), vec3(0.55, 0.48, 0.40), step(m.y, 1.83)); q = m; }
	float se2 = 0.45 / r.z; vec3 e = p + r * se2; if (e.y > 1.95) { vec2 g = vec2(e.x * 3.2, (e.y - 1.95) * 2.6); float rr = h2(vec2(floor(g.x), se)); vec2 u = vec2(fract(g.x) - 0.5, g.y); if (abs(u.x) < 0.36 && u.y > 0.75 - 0.65 * rr) { c = mod(se, 4.0) < 1.0 ? vec3(0.62, 0.36, 0.13) * (0.6 + 0.6 * rr) : 0.30 + 0.22 * cos(6.283 * (vec3(0.0, 0.2, 0.45) + rr + az.g)); q = e; } }
	vec3 lu = vec3(0.0); for (int i = -1; i <= 1; i++) { vec3 b = q - vec3(float(i) * an * 0.33, 0.75, 1.3); lu += vec3(1.0, 0.76, 0.48) / (0.35 + dot(b, b) * 0.55); }
	float ma = max(step(0.488, abs(UV.x - 0.5)), step(0.982, UV.y)); ma = max(ma, step(UV.y, 0.018)); ma = max(ma, step(abs(UV.x - 0.5), 0.007)); float fr = 0.04 + 0.96 * pow(1.0 - clamp(dot(-V, wn), 0.0, 1.0), 4.0);
	// el cristal refleja la calle: cielo arriba y la silueta de las casas de enfrente abajo
	vec3 R2 = reflect(V, wn); float sk = fract(sin(floor(dot(R2.xz, vec2(-wn.z, wn.x)) * 9.0 + wp.y * 0.0) * 12.99) * 43758.5); float casa = step(R2.y, 0.18 + 0.22 * sk);
	vec3 refl = mix(mix(vec3(0.55, 0.66, 0.80), vec3(0.85, 0.82, 0.74), clamp(1.0 - R2.y * 2.0, 0.0, 1.0)), vec3(0.30, 0.26, 0.20) * (0.7 + 0.5 * sk), casa);
	ALBEDO = mix(vec3(0.01), vec3(0.03), ma); EMISSION = c * lu * 0.62 * (1.0 - ma) * (1.0 - fr * 0.7) + refl * (0.10 + 0.55 * fr) * (1.0 - ma) * (1.0 - 0.6 * encendido); ROUGHNESS = 0.06; SPECULAR = 0.7;
}
