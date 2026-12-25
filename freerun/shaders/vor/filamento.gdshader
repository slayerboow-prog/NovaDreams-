shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Cinta de energía que siempre mira a cámara. VERTEX eje · NORMAL tangente · UV (lado, recorrido) · UV2 (ancho, semilla)
// COLOR: brillo/4, vaivén/2, peso del brazo, tipo/4. Nunca baja de un píxel: de lejos no parpadea.
#include "res://shaders/vor/comun.gdshaderinc"
uniform float fuerza = 1.0;
uniform float halo = 3.2;                // la cinta dibuja también su resplandor
varying float lum; varying float sem; varying float tipo; varying float alto;
void vertex() {
	float s = UV2.y, u = UV.y; tipo = COLOR.a * 4.0; sem = s;
	vec3 q = VERTEX; float va = COLOR.g * 2.0;
	q += brazos(VERTEX, COLOR.b) + ola(VERTEX);
	float t = reloj;
	float lib = va * u * u;
	q += vec3(sin(t * 0.5 + s * 40.0 + u * 5.0), sin(t * 0.41 + s * 70.0 + u * 4.0), cos(t * 0.46 + s * 23.0 + u * 6.0)) * lib * (tipo > 0.5 && tipo < 1.5 ? 0.9 : 1.7);
	float cd = 1.0 - smoothstep(0.0, 0.25, COLOR.b); vec3 q1 = cae(q + NORMAL, cd); q = cae(q, cd);
	alto = q.y;
	vec4 c = MODELVIEW_MATRIX * vec4(q, 1.0);
	vec3 tg = normalize((MODELVIEW_MATRIX * vec4(q1 - q, 0.0)).xyz);
	vec3 lado = cross(normalize(c.xyz), tg); lado /= max(length(lado), 0.12);
	float esc = length(MODEL_MATRIX[0].xyz);
	float px = -c.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float w = UV2.x * esc; float w2 = max(w, px * 0.85);
	lum = COLOR.r * 4.0 * mix(1.0, w / w2, 0.8);
	if (tipo > 0.5 && tipo < 1.5) { lum *= 0.65 + 0.5 * sin(t * 1.1 + s * 60.0); }
	float punta = tipo > 2.5 ? 1.0 : smoothstep(0.0, 0.06, u) * pow(1.0 - u, 0.6);
	c.xyz -= normalize(c.xyz) * mix(1.5, 0.15, smoothstep(84.0, 92.0, VERTEX.y)) * esc;          // un poco hacia la cámara: no se hunde en los pliegues
	c.xyz += lado * UV.x * w2 * halo * (0.35 + 0.65 * punta);
	lum *= tipo > 2.5 ? 1.0 - 0.8 * smoothstep(0.55, 1.0, u) : smoothstep(0.0, 0.10, u) * smoothstep(1.0, 0.72, u);
	POSITION = PROJECTION_MATRIX * c;
}
void fragment() {
	float x = abs(UV.x) * halo;
	float nuc = exp(-x * x * 2.2), aura = exp(-x * 1.5) * 0.22 * (1.0 - smoothstep(0.75, 1.0, abs(UV.x)));
	float pul = 0.35 + 1.25 * pow(texture(hebras, vec2(sem * 7.0, UV.y * 0.30 - reloj * (0.035 + 0.03 * fract(sem * 13.0)))).g, 2.0);
	if (tipo > 2.5) { pul = 0.8 + 0.35 * texture(hebras, vec2(sem, UV.y * 0.6 - reloj * 0.10)).g; }
	float r = length(vec3(0.0, alto, 0.0) - NUCLEO * vec3(0.0, 1.0, 0.0)) / 95.0;
	float f = smoothstep(r * 0.55, r * 0.55 + 0.25, forma);
	vec3 c = mix(ORO, CREMA, nuc * 0.6 + (tipo > 0.5 ? 0.25 : 0.0)) * nuc + ORO * aura;
	ALBEDO = c * lum * smoothstep(-130.0, 10.0, alto) * pul * f * fuerza * energia;
}
