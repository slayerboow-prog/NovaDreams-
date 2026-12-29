shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled;
// Aura pegada al cuerpo: contorno de luz que arde hacia arriba y hacia atrás.
uniform float fuerza = 0.0;
uniform vec3 tinte : source_color = vec3(0.2, 0.55, 1.0);
uniform vec3 cabeza = vec3(0.0, -999.0, 0.0);      // la cara queda limpia: el aura no le entra en ojos, boca ni barba
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; VERTEX += NORMAL * 0.004; }
float az(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ru(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(az(i), az(i + vec2(1, 0)), f.x), mix(az(i + vec2(0, 1)), az(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float n = ru(vec2((w.x + w.z) * 9.0, w.y * 6.0 - TIME * 7.0));
	float b = pow(clamp(f + (n - 0.5) * 0.30, 0.0, 1.0), 3.2);
	b *= 1.0 - smoothstep(0.62, 0.97, f);      // se deshace antes del borde: una línea dura dibujaba picos en la ropa y los bolsillos
	ALBEDO = tinte * b * 1.5;
	ALPHA = fuerza * smoothstep(0.15, 0.27, distance(w, cabeza));
}
