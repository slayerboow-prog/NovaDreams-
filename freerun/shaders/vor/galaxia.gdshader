shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform vec2 celda = vec2(0.0);
uniform float fuerza = 1.0;
uniform float reloj = 0.0;
uniform float vel = 0.004;
void fragment() {
	vec2 q = UV * 2.0 - 1.0; float r = length(q); float a = reloj * vel; q = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * q;
	ALBEDO = texture(atlas, (q * 0.485 + 0.5 + celda) * 0.5).rgb * smoothstep(1.0, 0.8, r) * fuerza;
}
