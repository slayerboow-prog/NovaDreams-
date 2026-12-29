shader_type spatial;
// Pluma de las sandalias aladas: luz azul con nervio y borde dorado.
render_mode unshaded, cull_disabled, blend_mix, depth_draw_opaque;
void fragment() {
	float v = abs(UV.y - 0.5) * 2.0;
	float aa = max(fwidth(v), 0.02);
	float borde = smoothstep(0.74 - aa, 0.74 + aa, v);
	float nervio = 1.0 - smoothstep(0.05, 0.05 + aa * 1.5, v);
	float barba = 0.5 + 0.5 * sin((UV.x * 14.0 - v * 3.0) * 3.14159);
	float late = 0.85 + 0.15 * sin(TIME * 3.0 + UV2.x * 9.0);
	vec3 c = mix(vec3(0.10, 0.42, 1.0), vec3(0.72, 0.93, 1.0), UV.x * 0.8 + barba * 0.14);
	c = mix(c, vec3(1.0, 0.76, 0.30), max(borde, nervio * 0.8));
	ALBEDO = c * late * 1.5;
	ALPHA = mix(0.86, 1.0, max(borde, nervio)) * smoothstep(0.0, 0.08, UV.x);
}
