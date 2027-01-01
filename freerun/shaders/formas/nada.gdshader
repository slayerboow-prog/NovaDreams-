shader_type spatial;
// No dibuja nada (una parte del cuerpo que otra sustituye)
render_mode unshaded, depth_draw_never, shadows_disabled;
void vertex() { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }
void fragment() { ALPHA = 0.0; }
