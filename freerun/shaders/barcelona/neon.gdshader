shader_type spatial;
uniform float encendido = 1.0;
render_mode unshaded, blend_add, cull_back, shadows_disabled;
uniform sampler2D ta : source_color, filter_linear_mipmap;
varying float az;
void vertex() { az = COLOR.r; }
void fragment() { float t = TIME; float f = 0.92 + 0.08 * sin(t * 47.0 + az * 60.0); if (az > 0.86) { f *= step(0.18, fract(sin(floor(t * 9.0 + az * 100.0)) * 437.5)); } ALBEDO = texture(ta, UV).rgb * mix(1.0, 1.9, encendido) * f; }
