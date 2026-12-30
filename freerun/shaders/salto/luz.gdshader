shader_type spatial;
render_mode unshaded, shadows_disabled;
// Lo que brilla por sí mismo: signos de los Ancestrales, ventanas de la ciudad de noche, brasas. COLOR es el color y su fuerza va en el alfa.
uniform float pulso = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float k = 1.0 + pulso * 0.35 * sin(TIME * 2.2 + wp.x * 0.7 + wp.z * 0.5);
	ALBEDO = COLOR.rgb * COLOR.a * 4.0 * k;
}
