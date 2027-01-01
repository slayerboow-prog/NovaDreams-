shader_type spatial;
// Estallido de la transformación: una burbuja que se abre
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tinte : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform float vida = 1.0;
void fragment() {
	float fr = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	ALBEDO = tinte.rgb * fr * 3.0;
	ALPHA = fr * vida;
}
