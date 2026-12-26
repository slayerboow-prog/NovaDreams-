shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Partículas doradas: la órbita la calcula la tarjeta gráfica. INSTANCE_CUSTOM: semilla, radio, altura, tamaño
uniform float reloj = 0.0;
uniform float fuerza = 1.0;
uniform float concentra = 0.0;           // 1: todas acuden al núcleo
uniform vec3 centro = vec3(0.0, 63.0, 14.6);
uniform float gira = 1.0;
varying float l;
void vertex() {
	vec4 k = INSTANCE_CUSTOM; float s = k.x;
	float a = s * 6283.0 + reloj * gira * (0.018 + 0.05 * fract(s * 91.0)) * (24.0 / (12.0 + k.y));
	vec3 q = vec3(sin(a) * k.y, k.z + 2.4 * sin(reloj * 0.23 + s * 500.0), cos(a) * k.y * 0.8);
	float cc = clamp(concentra * 1.6 - fract(s * 37.0) * 0.6, 0.0, 1.0);
	q = mix(q, centro + normalize(q - centro + 0.001) * 1.5, cc * cc);
	vec4 c = VIEW_MATRIX * MODEL_MATRIX * vec4(q, 1.0);
	float px = -c.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float w = k.w * length(MODEL_MATRIX[0].xyz), w2 = max(w, px * 1.1);
	l = (0.35 + 0.65 * pow(0.5 + 0.5 * sin(reloj * (0.6 + fract(s * 71.0)) + s * 900.0), 3.0)) * pow(w / w2, 1.2) * smoothstep(0.4, 2.0, -c.z);
	c.xy += VERTEX.xy * w2 * 2.0;
	POSITION = PROJECTION_MATRIX * c;
}
void fragment() { float d = length(UV * 2.0 - 1.0); ALBEDO = (vec3(1.0, 0.9, 0.7) * exp(-d * d * 14.0) + vec3(1.0, 0.55, 0.18) * exp(-d * 4.0) * 0.4 * smoothstep(1.0, 0.6, d)) * l * fuerza; }
