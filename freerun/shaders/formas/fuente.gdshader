shader_type spatial;
// Explosión de luz bajo los pies de la súper nova: llamaradas que suben en abanico. Mira a cámara, de pie.
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fuerza = 0.0;
uniform vec3 pie = vec3(0.0);
uniform vec3 camara = vec3(0.0);
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
void vertex() {
	vec3 p = pie + vec3(0.0, (1.0 - UV.y) * 1.5 - 0.06, 0.0);
	vec3 l = normalize(cross(vec3(0.0, 1.0, 0.0), camara - p) + vec3(1e-5));
	p += l * (UV.x - 0.5) * 2.6;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	vec2 q = vec2((UV.x - 0.5) * 2.0 * 1.3, (1.0 - UV.y) * 1.5 + 0.02);
	float r = length(q), a = atan(q.x, q.y);
	float n = texture(ruido, vec2(a * 0.55, r * 0.35 - TIME * 0.55)).r, n2 = texture(ruido, vec2(a * 1.7 + 0.4, r * 0.5 - TIME * 0.9)).r;
	float lengua = smoothstep(0.46, 0.72, n * 0.6 + n2 * 0.4);
	float raya = exp(-pow(abs(n2 - 0.5) * 30.0, 2.0));
	float cae = exp(-r * 2.9) * smoothstep(1.55, 0.9, abs(a) + 0.15);
	vec3 c = vec3(0.85, 0.34, 0.04) * (lengua * cae * 1.7 + cae * 0.35) + vec3(1.0, 0.64, 0.24) * (raya * cae * 1.9 + exp(-r * r * 34.0) * 1.1);
	c += vec3(0.55, 0.14, 1.0) * raya * exp(-r * 1.6) * smoothstep(0.4, 0.9, abs(a)) * 0.8;
	ALBEDO = c * fuerza;
	ALPHA = 1.0;
}
