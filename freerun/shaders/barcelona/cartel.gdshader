shader_type spatial;
#include "luces.gdshaderinc"
uniform sampler2D ta : source_color, filter_linear_mipmap;
varying float k; varying vec3 wp; varying vec3 wn;
void vertex() { k = floor(COLOR.r * 8.0); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() { vec3 c = texture(ta, vec2((clamp(UV.x, 0.004, 0.996) + k) / 8.0, UV.y)).rgb; ALBEDO = c * 0.8; ROUGHNESS = 0.35; EMISSION = c * (0.10 + 0.55 * encendido) + c * farolas(wp, wn) * 0.4; }
