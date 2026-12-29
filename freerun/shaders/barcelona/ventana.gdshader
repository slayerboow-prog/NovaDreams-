shader_type spatial;
uniform float encendido = 1.0;
// Ventana con habitación de verdad detrás (cuarto calculado por rayo), cortinas, carpintería y reflejo del cielo
varying vec3 wp; varying vec3 wn; varying vec3 az;
float h1(float x) { return fract(sin(x * 12.9898 + 4.1) * 437.585); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); az = COLOR.rgb; }
void fragment() {
	vec3 V = normalize(wp - CAMERA_POSITION_WORLD); vec3 T = normalize(cross(vec3(0.0, 1.0, 0.0), wn)); float sg = sign(dFdx(UV.x) * dot(dFdx(wp), T) + dFdy(UV.x) * dot(dFdy(wp), T));
	vec3 r = vec3(dot(V, T) * sg, -V.y, max(-dot(V, wn), 0.05)); vec2 tam = vec2(0.86, 2.2 * max(az.b, 0.5));
	vec3 lado = vec3(3.0, 2.7, 3.2); vec3 p = vec3((UV.x - 0.5) * tam.x + (h1(az.r) - 0.5) * 1.2, UV.y * tam.y + 0.35, 0.0);
	vec3 k = vec3((sign(r.x) * lado.x * 0.5 - p.x) / (abs(r.x) < 1e-4 ? 1e-4 : r.x), ((r.y > 0.0 ? lado.y : 0.0) - p.y) / (abs(r.y) < 1e-4 ? 1e-4 : r.y), lado.z / r.z);
	float s = min(k.x, min(k.y, k.z)); vec3 q = p + r * s; float az2 = h1(az.g + 2.0);
	vec3 pared = mix(vec3(0.52, 0.36, 0.22), mix(vec3(0.24, 0.34, 0.36), vec3(0.46, 0.20, 0.16), step(0.7, az2)), step(0.45, az2)); vec3 c;
	if (s == k.y) { c = r.y > 0.0 ? vec3(0.22, 0.12, 0.06) * (0.8 + 0.2 * step(0.5, fract(q.x * 3.0))) : vec3(0.60, 0.54, 0.46); }
	else if (s == k.z) { c = pared; vec2 f = vec2(q.x, q.y); if (abs(f.x - 0.55) < 0.42 && f.y > 1.05) { c = vec3(0.16, 0.08, 0.05) + 0.25 * step(0.35, fract(f.y * 2.6)) * vec3(h1(floor(f.x * 14.0)), h1(floor(f.x * 14.0) + 3.0), h1(floor(f.x * 14.0) + 7.0)) * step(0.12, fract(f.x * 14.0)); } if (abs(f.x + 0.65) < 0.34 && abs(f.y - 1.05) < 0.26) { c = mix(vec3(0.75, 0.62, 0.35), vec3(0.20, 0.34, 0.40) + 0.2 * sin(f.x * 20.0), step(abs(f.x + 0.65), 0.29) * step(abs(f.y - 1.05), 0.21)); } }
	else { c = pared * 0.72; }
	float lam = 1.0 / (0.55 + dot(q - vec3(0.0, 0.45, 1.6), q - vec3(0.0, 0.45, 1.6)) * 0.42);
	float on = step(0.40, h1(az.r * 3.1 + az.g)); vec3 tono = mix(vec3(1.0, 0.64, 0.32), mix(vec3(0.95, 0.86, 0.70), vec3(0.45, 0.62, 1.0), step(0.86, az2)), step(0.6, az2));
	vec3 den = c * mix(mix(vec3(0.20, 0.21, 0.24), vec3(0.10, 0.12, 0.18), encendido), tono * lam * 3.6 * mix(0.35, 1.0, encendido), on);
	float ab = mix(0.12, 0.42, h1(az.g * 5.0)); float cor = smoothstep(ab, ab + 0.015, abs(UV.x - 0.5)); float pl = 0.72 + 0.28 * sin(UV.x * 80.0 + sin(UV.y * 5.0));
	vec3 te = mix(vec3(0.70, 0.62, 0.50), vec3(0.45, 0.16, 0.12), step(0.7, h1(az.g))) * pl; den = mix(den, te * mix(vec3(0.05, 0.06, 0.09), tono * 0.95 * mix(0.25, 1.0, encendido), on), cor * step(0.25, h1(az.r + 5.0)));
	float ma = max(step(0.445, abs(UV.x - 0.5)), step(0.476, abs(UV.y - 0.5))); ma = max(ma, step(abs(UV.x - 0.5), 0.032)); ma = max(ma, step(abs(UV.y - 0.33), 0.012)); vec3 cm = mix(vec3(0.10, 0.05, 0.025), vec3(0.34, 0.32, 0.28), step(0.55, az2));
	float fr = 0.05 + 0.95 * pow(1.0 - clamp(dot(-V, wn), 0.0, 1.0), 4.0);
	ALBEDO = mix(vec3(0.01), cm, ma); EMISSION = den * (1.0 - ma) * (1.0 - fr * 0.7); ROUGHNESS = mix(0.06, 0.7, ma); SPECULAR = mix(0.75, 0.3, ma);
}
