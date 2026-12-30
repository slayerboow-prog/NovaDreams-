shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
uniform float abre = 1.0;
void fragment() { vec2 u = (UV - 0.5) * 2.0; float a = pow(max(1.0 - length(u * vec2(1.25, 1.0)), 0.0), 2.2) * abre; ALBEDO = vec3(0.26, 0.09, 0.95) * a * 0.75; }
