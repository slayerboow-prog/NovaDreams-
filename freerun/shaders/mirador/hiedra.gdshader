shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://shaders/mirador/revelado.gdshaderinc"
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
void vertex() { float k = textureLod(ruido, VERTEX.xz * 0.06 + TIME * 0.03, 0.0).r - 0.5; VERTEX += vec3(k, 0.0, k * 0.6) * 0.10; }
void fragment() { ALBEDO = sin_tono(COLOR.rgb); }
