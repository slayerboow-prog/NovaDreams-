shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// La última llama: un corazón casi blanco y lenguas de oro viejo. Va en un cartel que mira a la cámara.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float vida = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= length(MODEL_MATRIX[0].xyz);
}
void fragment() {
	vec2 p = (UV - vec2(0.5, 0.60)) * 2.0;
	float n = texture(ruido, vec2(p.x * 0.35, p.y * 0.30 + TIME * 0.55)).r;
	float m = texture(ruido, vec2(p.x * 0.8 + 0.3, p.y * 0.55 + TIME * 0.9)).g;
	p.x += (n - 0.5) * 0.55 * smoothstep(0.1, -1.0, p.y);
	float sube = max(-p.y, 0.0);
	float w = 0.34 * (1.0 - smoothstep(0.0, 1.05, sube)) + 0.02;
	float cuerpo = exp(-pow(p.x / w, 2.0)) * smoothstep(0.42, 0.0, p.y) * smoothstep(1.1, 0.2, sube + (m - 0.5) * 0.7);
	float halo = exp(-dot(p, p) * 3.2) * 0.28;
	float cor = exp(-dot(p * vec2(4.2, 3.0), p * vec2(4.2, 3.0)));
	float borde = smoothstep(1.0, 0.7, max(abs(UV.x - 0.5), abs(UV.y - 0.5)) * 2.0);
	ALBEDO = (vec3(1.0, 0.50, 0.13) * (cuerpo * 1.7 + halo) + vec3(1.0, 0.88, 0.66) * cor * 1.6) * vida * borde;
}
