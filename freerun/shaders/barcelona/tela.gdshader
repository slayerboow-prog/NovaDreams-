shader_type spatial;
render_mode cull_disabled;
#include "luces.gdshaderinc"
varying vec3 li;
// Ropa tendida, sombrillas y banderines: se mueven con el aire, sujetos por arriba (UV.y = 0). rayas: toldos
uniform float rayas = 0.0;
uniform float aire = 1.0;
void vertex() {
	li = farolas((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, vec3(0.0, 1.0, 0.0));
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float t = TIME * 2.3 + w.x * 0.9 + w.z * 0.7; float k = UV.y * UV.y * aire;
	VERTEX += NORMAL * (sin(t) * 0.09 + sin(t * 2.7 + UV.x * 6.0) * 0.035) * k;
}
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.0)); if (rayas > 0.5) { c = mix(c, vec3(0.80, 0.76, 0.68), step(0.5, fract(UV.x))); }
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = c * (0.92 + 0.08 * sin(UV.x * 40.0)); EMISSION = c * (vec3(0.04) + li * 1.0); ROUGHNESS = 0.95; SPECULAR = 0.1;
}
