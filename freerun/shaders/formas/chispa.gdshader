shader_type spatial;
// Chispa alargada en la dirección en la que vuela (la partícula trae su eje Y alineado con la velocidad)
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tinte : source_color = vec4(1.0, 0.7, 0.3, 1.0);
uniform float fuerza = 2.4;
uniform float largo = 3.2;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz, y = MODEL_MATRIX[1].xyz;
	float t = length(y);
	vec3 l = normalize(cross(y, INV_VIEW_MATRIX[3].xyz - c) + vec3(1e-6));
	vec3 p = c + y * (UV.y - 0.5) * largo + l * (UV.x - 0.5) * t * 0.55;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float a = exp(-q.x * q.x * 9.0) * pow(max(1.0 - abs(q.y), 0.0), 1.3);
	ALBEDO = (tinte.rgb * a + vec3(1.0, 0.95, 0.88) * pow(a, 3.0)) * COLOR.rgb * fuerza;
	ALPHA = COLOR.a;
}
