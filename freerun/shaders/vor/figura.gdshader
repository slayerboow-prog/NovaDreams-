shader_type spatial;
render_mode unshaded;
// Quien mira: casi una silueta, con el canto dorado de la luz de VOR.
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	ALBEDO = vec3(0.020, 0.016, 0.018) + vec3(1.0, 0.62, 0.28) * f * (0.25 + 0.75 * clamp(n.y * 0.6 + 0.4 - n.z * 0.3, 0.0, 1.0)) * 0.8;
}
