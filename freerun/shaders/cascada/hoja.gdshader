shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Velo de luz que cierra el paso: hilos de oro que suben, más vivos por abajo y en los bordes.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float vivo = 1.0;
void fragment() {
	float a = texture(ruido, vec2(UV.x * 2.2, UV.y * 0.35 + TIME * 0.10)).r;
	float b = texture(ruido, vec2(UV.x * 5.0 + 0.3, UV.y * 0.20 + TIME * 0.17)).g;
	float hilo = smoothstep(0.50, 0.78, a * 0.6 + b * 0.5);
	float borde = exp(-min(min(UV.x, 1.0 - UV.x) * 26.0, (1.0 - UV.y) * 16.0));
	float alto = smoothstep(0.0, 0.55, UV.y);
	ALBEDO = vec3(1.0, 0.56, 0.17) * (hilo * 0.42 * alto + borde * 0.9 + 0.035) * vivo;
}
