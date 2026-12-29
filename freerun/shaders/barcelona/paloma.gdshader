shader_type spatial;
render_mode cull_disabled;
// Alas: INSTANCE_CUSTOM.x = 1 volando
void vertex() { float s = UV.x; float a = INSTANCE_CUSTOM.x; float b = sin(TIME * 34.0 + INSTANCE_CUSTOM.y * 40.0) * 0.9;
	vec3 abierta = VERTEX + vec3(s * 0.06, abs(s) * b * 0.17, 0.0); vec3 plegada = vec3(VERTEX.x * 0.32, 0.12, VERTEX.z * 0.9 - 0.04); VERTEX = mix(plegada, abierta, a); }
void fragment() { ALBEDO = vec3(0.26, 0.29, 0.35); ROUGHNESS = 0.8; }
