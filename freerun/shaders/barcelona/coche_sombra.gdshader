shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
// Sombra de contacto bajo el coche
void fragment() { vec2 q = abs(UV - 0.5) * 2.0; ALBEDO = vec3(0.0); ALPHA = 0.72 * (1.0 - smoothstep(0.70, 1.0, q.x)) * (1.0 - smoothstep(0.84, 1.0, q.y)); }
