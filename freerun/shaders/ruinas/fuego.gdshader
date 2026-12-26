shader_type spatial;
// Llama de pebetero: un plano que mira a la cámara y ondula hacia arriba. Barato: sin texturas ni partículas.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float fuerza = 2.4;
varying float fase;

float az(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.5); }
float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(az(i), az(i + vec2(1, 0)), f.x), mix(az(i + vec2(0, 1)), az(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	fase = fract(o.x * 0.37 + o.z * 0.61) * 20.0;
	vec3 z = normalize(vec3(INV_VIEW_MATRIX[3].x - o.x, 0.0, INV_VIEW_MATRIX[3].z - o.z));
	mat4 m = mat4(vec4(cross(vec3(0, 1, 0), z), 0.0), vec4(0, 1, 0, 0), vec4(z, 0.0), vec4(o, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

void fragment() {
	float y = 1.0 - UV.y;
	float t = TIME * 1.7 + fase;
	float n = ruido(vec2(UV.x * 4.0, y * 3.0 - t * 1.6)) * 0.65 + ruido(vec2(UV.x * 9.0 + 3.0, y * 6.0 - t * 2.7)) * 0.35;
	float x = (UV.x - 0.5) * 2.0 + (n - 0.5) * 1.1 * y;
	float ancho = 0.62 * pow(max(1.0 - y, 0.0), 0.65) * smoothstep(-0.05, 0.16, y);
	float d = 1.0 - abs(x) / max(ancho * (0.7 + 0.6 * n), 0.001);
	float a = smoothstep(0.0, 0.45, d) * smoothstep(1.0, 0.6, y + (1.0 - n) * 0.35);
	vec3 c = mix(vec3(1.0, 0.2, 0.03), vec3(1.0, 0.72, 0.28), smoothstep(0.15, 0.9, d * (1.25 - y)));
	ALBEDO = c * a * fuerza;
}
