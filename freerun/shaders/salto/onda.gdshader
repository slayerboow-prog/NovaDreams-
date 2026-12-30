shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Onda de choque a ras de suelo: un aro de luz que se abre y se apaga (`vida` va de 0 a 1)
uniform float vida = 0.0;
uniform vec3 color : source_color = vec3(1.0, 0.85, 0.6);
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float aro = exp(-pow((r - 0.86) * 9.0, 2.0)) + exp(-pow((r - 0.86) * 28.0, 2.0)) * 1.5;
	ALBEDO = color * aro * 2.2 * (1.0 - vida) * (1.0 - vida);
}
