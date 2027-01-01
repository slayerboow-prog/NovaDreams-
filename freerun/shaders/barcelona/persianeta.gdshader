shader_type spatial;
render_mode cull_disabled;
#include "luces.gdshaderinc"
// Persiana de cordel: lamas de madera pintada enrolladas o echadas por fuera de la barandilla. UV.y en metros
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() { float f = fract(UV.y * 26.0); float ce = (1.0 - smoothstep(10.0, 26.0, length(VERTEX))) * (1.0 - smoothstep(0.22, 0.55, fwidth(UV.y * 26.0)));      // si una lama no llega a dos puntos de pantalla, liso: sin aguas
 vec3 c = pow(COLOR.rgb, vec3(2.0)); float s = smoothstep(0.0, 0.28, f) * smoothstep(1.0, 0.72, f); c *= mix(0.80, 0.42 + 0.75 * s, ce);
	c *= 0.96 - 0.10 * ce + 0.2 * ce * fract(sin(floor(UV.y * 26.0) * 12.9 + floor(wp.x + wp.z)) * 437.5); c *= 1.0 - 0.5 * smoothstep(0.012, 0.004, abs(abs(UV.x - 0.5) - 0.3)) * ce; if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = c; ROUGHNESS = 0.75; EMISSION = c * farolas(wp, wn); }
