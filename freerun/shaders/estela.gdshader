shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Estela de luz: núcleo casi blanco y bordes de color que se apagan. COLOR.a es lo viva que está.
void fragment() {
	float b = 1.0 - abs(UV.y * 2.0 - 1.0);
	float n = smoothstep(0.55, 1.0, b) * UV2.x;
	ALBEDO = mix(COLOR.rgb * 1.6, vec3(1.7), n * 0.75);
	ALPHA = COLOR.a * (b * b * 0.75 + n * 0.5);
}
