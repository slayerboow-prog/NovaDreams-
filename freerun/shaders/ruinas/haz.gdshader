shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
void fragment() {
	float borde = pow(abs(dot(NORMAL, VIEW)), 2.0);
	float sube = 1.0 - UV.y * 2.0;
	float pulso = 0.8 + 0.2 * sin(TIME * 1.7 + sube * 9.0);
	ALBEDO = vec3(0.35, 0.72, 1.0) * borde * pulso * pow(clamp(UV.y * 2.0, 0.0, 1.0), 1.3) * 0.55;
}
