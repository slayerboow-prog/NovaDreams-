shader_type canvas_item;
render_mode blend_mix, unshaded;
// Líneas de velocidad de manga: cuñas afiladas que entran desde los bordes, redibujadas a saltos como en animación, con el centro libre.
uniform float fuerza = 0.0;
uniform float t = 0.0;
uniform vec3 tinte : source_color = vec3(0.75, 0.88, 1.0);
float h(float n) { return fract(sin(n * 91.7) * 43758.5453); }
float cunas(float a, float r, float n, float paso) {
	float x = a / 6.28318 * n, i = floor(x), s = h(i + paso * 37.0);
	float entra = mix(0.98, 0.52, h(i * 3.1 + paso * 11.0) * fuerza);
	float ancho = clamp((r - entra) / 0.55, 0.0, 1.0) * mix(0.18, 0.46, h(i + 7.0));
	return smoothstep(ancho, ancho * 0.1, abs(fract(x) - 0.5)) * step(0.62, s) * step(0.001, ancho);
}
void fragment() {
	vec2 p = (UV - vec2(0.5, 0.54)) * 2.0;
	float r = length(p * vec2(0.92, 0.98)), a = atan(p.y, p.x) + 3.14159;
	float paso = floor(t * 20.0);
	float m = max(cunas(a, r, 64.0, paso), cunas(a + 0.03, r, 150.0, paso + 5.0) * 0.6);
	COLOR = vec4(mix(tinte, vec3(1.0), 0.7), m * fuerza * 0.42 * smoothstep(0.5, 1.15, r));
}
