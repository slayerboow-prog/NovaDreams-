shader_type spatial;
// Jirón de materia oscura: humo negro deshilachado con el filo violeta
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying flat float azar;
void vertex() {
	azar = fract(sin(float(INSTANCE_ID) * 91.7) * 437.5);
	float a = azar * 6.283 + TIME * (azar - 0.5) * 1.4;
	float t = length(MODEL_MATRIX[0].xyz);
	mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = mv * mat4(vec4(cos(a) * t, sin(a) * t, 0, 0), vec4(-sin(a) * t, cos(a) * t, 0, 0), vec4(0, 0, t, 0), vec4(0, 0, 0, 1));
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float n = texture(ruido, UV * 0.55 + vec2(azar * 3.1, azar * 7.7) + vec2(0.0, TIME * 0.06)).r;
	float a = smoothstep(0.0, 0.55, (1.0 - d) * 1.25 - (1.0 - n) * 0.55);
	float filo = smoothstep(0.02, 0.35, a) * (1.0 - smoothstep(0.35, 0.95, a));
	ALBEDO = vec3(0.006, 0.003, 0.012) + vec3(0.34, 0.06, 0.62) * filo * (0.35 + n);
	ALPHA = a * COLOR.a;
}
