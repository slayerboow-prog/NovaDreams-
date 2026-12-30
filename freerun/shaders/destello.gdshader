shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Punto de soldadura: el arco, pequeño e intermitente, de donde salen las chispas (Pisoton). `u` 0..1.
uniform float u = 0.0;
uniform float semilla = 0.0;
uniform vec3 tinte : source_color = vec3(1.0, 0.7, 0.4);
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float parpadea = 0.45 + 0.55 * fract(sin(floor(u * 9.0) * 12.9 + semilla) * 437.5);
	ALBEDO = mix(vec3(1.0, 0.52, 0.18), vec3(1.0, 0.95, 0.85), smoothstep(0.30, 0.05, r));
	ALPHA = (smoothstep(0.22, 0.04, r) + 0.28 * pow(max(1.0 - r, 0.0), 3.0)) * parpadea * (1.0 - smoothstep(0.5, 1.0, u));
}
