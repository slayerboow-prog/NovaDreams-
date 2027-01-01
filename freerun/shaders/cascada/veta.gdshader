shader_type spatial;
render_mode unshaded, shadows_disabled;
// Vetas de la sala: apagadas hasta que les llega la onda que sale del centro; luego laten.
uniform vec3 centro = vec3(0.0);
uniform float onda = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = distance(wp, centro);
	float k = smoothstep(0.0, 2.5, onda - d);
	float frente = exp(-pow((onda - d) * 0.5, 2.0)) * step(0.1, onda);
	ALBEDO = vec3(0.020, 0.014, 0.010) + vec3(1.0, 0.56, 0.17) * (k * (0.95 + 0.25 * sin(TIME * 1.7 - d * 0.5)) + frente * 3.5);
}
