shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Chispas de soldadura: gotas de metal al rojo que salen despedidas, caen, rebotan y se apagan. Todo el vuelo se calcula aquí.
// INSTANCE_CUSTOM: xyz velocidad (m/s) · w vida (s). COLOR: r retraso · g grosor.
uniform float t = 9.0;
varying float edad;
varying float largo;
vec3 vuela(vec3 v, float s) {
	float d = (1.0 - exp(-1.9 * s)) / 1.9;                 // el aire las frena
	float y = v.y * d - 4.6 * s * s;
	return vec3(v.x * d, y < 0.0 ? abs(sin(min(-y, 1.2) * 2.6)) * 0.13 * exp(y * 1.6) : y, v.z * d);
}
void vertex() {
	float s = t - COLOR.r;
	edad = s / INSTANCE_CUSTOM.w;
	vec3 a = (MODEL_MATRIX * vec4(vuela(INSTANCE_CUSTOM.xyz, max(s, 0.0)), 1.0)).xyz;
	vec3 b = (MODEL_MATRIX * vec4(vuela(INSTANCE_CUSTOM.xyz, max(s - 0.032, 0.0)), 1.0)).xyz;
	vec3 e = a - b;
	vec3 m = mix(b, a, VERTEX.y + 0.5);
	vec3 vis = CAMERA_POSITION_WORLD - m;
	vec3 l = cross(e + vec3(0.0, 0.0001, 0.0), vis);
	float dist = length(vis);
	float g = (0.0045 + 0.0055 * COLOR.g) * (1.0 - 0.6 * clamp(edad, 0.0, 1.0));
	g = max(g, dist * 0.0011);                              // de lejos no baja de un píxel: no parpadea
	m += normalize(l) * VERTEX.x * 2.0 * g + normalize(e + vec3(0.0, 0.0001, 0.0)) * VERTEX.y * 2.0 * g;
	if (s < 0.0 || edad > 1.0) m = vec3(0.0, -9999.0, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(m, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	largo = UV.y;
}
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float cola = 1.0 - UV.y;                               // 1 en la cabeza, 0 en la cola
	float calor = clamp((1.0 - edad) * (0.45 + 0.75 * cola), 0.0, 1.0);
	vec3 c = mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.55, 0.12), smoothstep(0.0, 0.45, calor));
	c = mix(c, vec3(1.0, 0.93, 0.70), smoothstep(0.45, 0.85, calor) * (1.0 - 0.5 * x));
	ALBEDO = c * (0.9 + 1.3 * calor);
	ALPHA = (1.0 - x * x) * smoothstep(0.0, 0.35, cola) * (1.0 - smoothstep(0.75, 1.0, edad));
}
