shader_type spatial;
// Destello alargado de los ojos
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tinte : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform float fuerza = 1.0;
uniform vec2 tam = vec2(0.34, 0.05);
uniform float giro = 0.0;
void vertex() {
	vec4 c = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	vec2 q = (UV - 0.5) * tam;
	c.xy += mat2(vec2(cos(giro), sin(giro)), vec2(-sin(giro), cos(giro))) * q;
	c.xyz *= 1.0 - 0.05 / max(length(c.xyz), 0.2);
	POSITION = PROJECTION_MATRIX * c;
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float raya = exp(-p.y * p.y * 90.0) * pow(max(1.0 - abs(p.x), 0.0), 2.2);
	float bola = exp(-dot(p * vec2(tam.x / tam.y, 1.0), p * vec2(tam.x / tam.y, 1.0)) * 3.2);
	ALBEDO = (tinte.rgb * (raya * 1.3 + bola * 0.9) + vec3(1.0, 0.95, 0.92) * (raya * raya * 0.9 + bola * bola)) * fuerza;
	ALPHA = 1.0;
}
