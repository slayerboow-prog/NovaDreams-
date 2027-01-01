shader_type spatial;
// Jirón de materia oscura: humo negro deshilachado con el filo violeta
render_mode unshaded, fog_disabled, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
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
	vec2 q = UV - 0.5;
	vec2 o = vec2(azar * 3.1, azar * 7.7);
	vec2 tw = vec2(texture(ruido, UV * 0.35 + o).r, texture(ruido, UV * 0.35 + o.yx + 0.4).r) - 0.5;
	float d = length(q + tw * 0.55) * 2.0;
	float n = texture(ruido, UV * 1.15 + o + tw * 0.7 + vec2(0.0, TIME * 0.05)).r;
	float borde = max(abs(q.x), abs(q.y)) * 2.0;
	float a = smoothstep(0.0, 0.10, n * 1.35 - d * 0.95 - 0.22 - (1.0 - COLOR.a) * 0.55) * smoothstep(1.0, 0.8, borde);      // tinta en el agua: se deshace por dentro
	float filo = a * (1.0 - smoothstep(0.10, 0.40, n * 1.35 - d * 0.95 - 0.22));
	ALBEDO = vec3(0.004, 0.002, 0.009) + vec3(0.30, 0.05, 0.62) * filo * 0.55;
	ALPHA = a * 0.96 * smoothstep(0.0, 0.3, COLOR.a);
}
