shader_type spatial;
// Cresta de fuego de la súper nova: cuernos de llama a los lados de la cabeza. VERTEX = línea central · NORMAL = hacia dónde crece · UV2.x azar
render_mode unshaded, fog_disabled, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fuerza = 0.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying float az;
void vertex() {
	az = UV2.x;
	float u = UV.x;
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 tg = normalize(mat3(MODEL_MATRIX) * NORMAL);
	p += vec3(sin(TIME * 5.0 + az * 20.0 + u * 5.0), 0.4 * sin(TIME * 6.3 + az * 9.0), cos(TIME * 4.3 + az * 13.0 + u * 4.0)) * 0.022 * u * u;
	vec3 l = normalize(cross(tg, INV_VIEW_MATRIX[3].xyz - p) + vec3(1e-5));
	float an = UV2.y * 1.55 * sin(3.1416 * pow(clamp(u * 0.94 + 0.06, 0.0, 1.0), 0.62)) * mix(0.3, 1.0, fuerza);
	p += l * (UV.y - 0.5) * 2.0 * an;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	float u = UV.x, v = abs(UV.y - 0.5) * 2.0;
	float n = texture(ruido, vec2(u * 0.8 - TIME * 0.55 + az, UV.y * 0.45 + az * 3.0)).r;
	float canto = exp(-pow((v - 0.80) * 8.5, 2.0));
	float veta = exp(-pow(abs(n - 0.5) * 24.0, 2.0));
	vec3 c = vec3(0.82, 0.33, 0.035) * (canto * 1.5 + veta * 0.9 + 0.30 * smoothstep(0.4, 0.7, n)) + vec3(1.0, 0.62, 0.20) * (pow(canto, 3.0) * 1.3 + veta * veta * 0.7);
	float f = smoothstep(1.0, 0.72, u) * smoothstep(1.0, 0.93, v) * fuerza;
	ALBEDO = (c * 0.85 + vec3(0.06, 0.018, 0.004)) * f;
	ALPHA = 0.88 * f * (1.0 - u * 0.6);
}
