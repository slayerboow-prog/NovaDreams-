shader_type spatial;
// El resplandor de las plumas de la súper nova: la misma pluma un poco hinchada, solo luz y muy suave
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float hincha = 0.014;
uniform float fuerza = 1.0;
varying float az;
void vertex() { az = COLOR.r; float u = UV.x; VERTEX += vec3(sin(TIME * 2.1 + az * 20.0), 0.0, cos(TIME * 1.8 + az * 17.0)) * 0.016 * u * u + NORMAL * hincha; }
void fragment() {
	float u = UV.x, v = abs(UV.y - 0.5) * 2.0;
	float f = pow(v, 1.6) * smoothstep(1.0, 0.80, v) * smoothstep(1.0, 0.6, u) * smoothstep(0.0, 0.10, u);
	ALBEDO = vec3(0.95, 0.40, 0.07) * f * 0.26 * fuerza; ALPHA = 1.0;
}
