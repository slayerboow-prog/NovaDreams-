shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
// Fogonazo del impacto: estrella de púas desiguales mirando siempre a la cámara. Dura cuatro o cinco fotogramas. `u` 0..1.
uniform float u = 0.0;
uniform float semilla = 0.0;
uniform vec3 tinte : source_color = vec3(0.2, 0.55, 1.0);
float az(float n) { return fract(sin(n * 91.7 + semilla) * 43758.5453); }
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(0.78, 1.0);
	float r = length(p), a = (atan(p.y, p.x) / 6.28318 + 0.5) * 22.0, i = floor(a);
	float largo = mix(0.25, 1.0, pow(az(i), 1.7)) * mix(0.75, 1.0, smoothstep(0.0, 0.35, u));
	float w = 0.5 * (1.0 - r / largo);
	float pua = smoothstep(w, w * 0.6, abs(fract(a) - 0.5)) * step(r, largo);
	float cen = smoothstep(0.24, 0.10, r);
	float v = 1.0 - smoothstep(0.35, 1.0, u);
	ALBEDO = mix(tinte * 1.3, vec3(1.6), max(cen, smoothstep(0.62, 0.0, r / largo)));
	ALPHA = max(pua, cen) * v;
}
