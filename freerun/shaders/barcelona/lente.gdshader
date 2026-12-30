shader_type spatial;
render_mode unshaded;
// Semáforo: COLOR del modelo dice qué lente es (r, ámbar, verde); ciclo de 18 s, y los cruces se alternan. modo 1: faros y pilotos
uniform int modo = 0;
varying vec3 q; varying float fa;
void vertex() { q = COLOR.rgb; vec3 o = MODEL_MATRIX[3].xyz; fa = step(0.5, fract(floor(o.x / 9.0) * 0.5)) * 9.0; }
void fragment() {
	if (modo == 1) { ALBEDO = q.g > 0.9 ? vec3(0.85, 0.85, 0.80) * 0.55 : pow(q, vec3(1.8)) * 0.8; }
	else { float t = mod(TIME + fa, 18.0); float ve = step(t, 8.0); float am = step(8.0, t) * step(t, 10.0); float ro = step(10.0, t); float on = q.r > 0.5 ? ro : (q.g > 0.5 ? am : ve); vec3 c = q.r > 0.5 ? vec3(1.0, 0.08, 0.04) : (q.g > 0.5 ? vec3(1.0, 0.55, 0.05) : vec3(0.10, 1.0, 0.45)); ALBEDO = c * mix(0.07, 2.4, on); }
	EMISSION = clamp(EMISSION, vec3(0.0), vec3(6.0));      // en los bordes suavizados las variables se salen de la pieza: sin esto, puntos blancos
}
