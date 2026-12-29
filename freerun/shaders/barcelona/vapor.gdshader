shader_type spatial;
#include "luces.gdshaderinc"
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying float se; varying vec3 lu;
void vertex() { vec3 o = MODEL_MATRIX[3].xyz; se = fract(o.x * 0.37 + o.z * 0.71); lu = farolas(o + vec3(0.0, 1.0, 0.0), vec3(0.0, 1.0, 0.0)); vec3 e = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z)); vec3 p = o + e * VERTEX.x * (1.0 + UV.y * 0.0) + vec3(0.25 * sin(TIME * 0.5 + se * 6.0) * (1.0 - UV.y), VERTEX.y, 0.0); POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0); }
void fragment() { float n = texture(ruido, vec2(UV.x * 0.22 + se, UV.y * 0.34 + TIME * 0.055)).r * texture(ruido, vec2(UV.x * 0.41 - se, UV.y * 0.55 + TIME * 0.10)).g; float b = smoothstep(0.5, 0.05, abs(UV.x - 0.5) / (0.35 + 0.65 * (1.0 - UV.y))); float v = smoothstep(0.0, 0.45, UV.y) * smoothstep(1.02, 0.85, UV.y); ALBEDO = vec3(0.30, 0.28, 0.32) + lu * 0.9; ALPHA = clamp((n - 0.12) * 2.2, 0.0, 1.0) * b * v * 0.55; }
