shader_type spatial;
render_mode unshaded, cull_disabled;
// Vestiduras: tela hecha de materia cósmica. La luz es suya (núcleo, corona, manos y nubes), así no gasta luces.
#include "res://shaders/vor/comun.gdshaderinc"
uniform float caida = 0.0;               // 1: esta pieza cae sin fin
uniform float deshilado = 0.0;           // cuánto se deshace el bajo
uniform float claro = 0.0;               // telas de arriba, más claras y translúcidas
uniform vec3 mano_a = vec3(-57.0, 61.0, 24.0);
uniform vec3 mano_b = vec3(60.0, 57.0, 18.0);
varying vec3 p;
varying vec3 n;
varying vec3 tg;
varying vec3 ojo;
varying float br;
void vertex() {
	br = COLOR.b;
	VERTEX = cae(VERTEX + brazos(VERTEX, br) + ola(VERTEX), caida);
	p = VERTEX; n = NORMAL; tg = TANGENT;
	ojo = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}
float luz(vec3 N, vec3 L, float r) { float d = length(L); return clamp(dot(N, L / d) * 0.6 + 0.4, 0.0, 1.0) / (1.0 + d * d / (r * r)); }
void fragment() {
	float h = COLOR.r, v = COLOR.g, borde = COLOR.a, t = reloj;
	vec3 a = texture(hebras, vec2(UV.x * 0.9, UV.y * 0.55 - t * 0.012)).rgb;
	vec3 b = texture(hebras, vec2(UV.x * 0.37 + 0.31, UV.y * 0.8 - t * 0.03)).rgb;
	float e = 0.006;
	float d1 = texture(hebras, vec2((UV.x + e) * 0.9, UV.y * 0.55 - t * 0.012)).g - a.g;
	// jirones: el borde se rompe siguiendo las hebras
	float hondo = caida * (1.0 - smoothstep(-165.0, -18.0, p.y));
	float roto = max(max(1.0 - borde, smoothstep(0.80, 1.0, v) * deshilado), hondo * 0.95);
	float q = a.g * 0.55 + b.b * 0.55 + 0.02 - roto * 1.08;
	if (q < 0.0) { discard; }
	float quema = (1.0 - smoothstep(0.0, 0.045, q)) * step(0.02, roto);
	// manifestación: crece desde el pecho
	float r = length((p - NUCLEO) * vec3(1.0, 0.8, 1.0)) / 95.0;
	float k = forma * 1.5 - r - b.b * 0.35;
	if (k < 0.0) { discard; }
	quema += (1.0 - smoothstep(0.0, 0.09, k)) * step(forma, 0.995) * 1.5;
	vec3 N = normalize(n + tg * d1 * 1.7);
	vec3 V = normalize(ojo - p);
	if (dot(normalize(n), V) < 0.0) { N = -N; }
	float nv = clamp(dot(N, V), 0.0, 1.0);
	float valle = smoothstep(0.02, 0.55, h);
	float cresta = smoothstep(0.55, 0.95, h);
	vec3 tela = mix(vec3(0.040, 0.036, 0.046), vec3(0.33, 0.285, 0.275), clamp(claro * 0.8 + 0.45 * a.g * a.g * cresta + 0.12 * a.b, 0.0, 1.0)) * (0.30 + 0.95 * valle);
	// luces propias
	vec3 L = CREMA * luz(N, NUCLEO + vec3(0.0, 0.0, 7.0) - p, 15.0) * 5.0;
	L += CREMA * luz(N, CABEZA + vec3(0.0, 2.0, -6.0) - p, 20.0) * 4.2;
	L += ORO * luz(N, mano_a + brazo_der - p, 13.0) * 4.0 + ORO * luz(N, mano_b + brazo_izq - p, 13.0) * 4.0;
	float bajo = (1.0 - smoothstep(8.0, 52.0, p.y)) * smoothstep(-90.0, 0.0, p.y);
	L += ORO * bajo * (0.55 + 0.75 * clamp(-N.y * 0.6 + 0.4 + abs(N.x) * 0.4, 0.0, 1.0)) * 1.5;
	L += vec3(0.16, 0.20, 0.46) * clamp(N.y * 0.5 + N.x * 0.35 + 0.25, 0.0, 1.0) * 1.3;
	L += vec3(0.50, 0.46, 0.58) * (0.30 + 0.70 * valle);
	vec3 c = tela * L * (0.45 + 0.55 * valle);
	// materia cósmica dentro de la tela
	float neb = smoothstep(0.42, 0.8, b.b * 0.6 + a.g * 0.35);
	// luz que atraviesa el paño: calor en las zonas finas
	float fino = (0.10 + 0.90 * smoothstep(0.35, 0.9, a.g * 0.6 + b.b * 0.55)) * (0.35 + 0.65 * cresta);
	c += vec3(0.62, 0.34, 0.13) * fino * (0.08 + 0.14 * claro + 0.50 * bajo * bajo) * (0.35 + 0.65 * (1.0 - nv)) * energia;
	c += mix(vec3(0.010, 0.012, 0.040), vec3(0.035, 0.012, 0.045), a.b) * neb * (1.0 - cresta);
	vec2 cu = UV * vec2(34.0, 60.0); vec2 ci = floor(cu); float az = fract(sin(dot(ci, vec2(12.99, 78.23))) * 43758.5);
	vec2 cp = fract(cu) - 0.5 - (vec2(fract(az * 91.7), fract(az * 37.3)) - 0.5) * 0.6;
	c += CREMA * step(0.93, az) * smoothstep(0.10, 0.0, length(cp)) * (0.4 + 0.6 * sin(t * 1.3 + az * 90.0)) * 0.8 * smoothstep(0.0, 0.002, 0.06 - fwidth(cu.x) * 0.2);
	// hebras de energía sobre los pliegues, con pulsos que bajan
	float pulso = 0.35 + 1.1 * pow(texture(hebras, vec2(UV.x * 0.11, v * 0.35 - t * 0.035)).g, 2.0);
	float fina = smoothstep(0.84 - 0.5 * fwidth(a.r), 1.0 + 0.5 * fwidth(a.r), a.r) * (0.25 + 0.75 * cresta);
	float ancha = smoothstep(0.93, 1.0, b.g) * cresta;
	float cerca = 0.35 + 1.0 / (1.0 + pow(length(p - CABEZA) / 34.0, 2.0)) + 0.65 * bajo + 0.7 * br;
	c += (ORO * fina * 0.75 + CREMA * ancha * 0.55) * pulso * cerca * energia;
	// contorno encendido
	float f = pow(1.0 - nv, 2.4);
	c += mix(ORO, CREMA, f) * f * (0.42 + 1.0 * a.r) * (0.35 + cerca * 0.6) * energia * (0.4 + 0.6 * valle);
	c += mix(ORO, CREMA, 0.4) * quema * 0.75;
	// silueta primero, materia después
	c *= mix(0.35, 1.0, smoothstep(0.75, 1.0, forma));
	// hacia abajo la luz no llega: se hunde en el espacio
	c *= mix(1.0, 0.05, 1.0 - smoothstep(-110.0, 25.0, p.y));
	ALBEDO = c;
}
