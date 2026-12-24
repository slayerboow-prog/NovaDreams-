shader_type canvas_item;
render_mode blend_add;
// Líneas de velocidad de los desafíos: trazos inclinados que cruzan la pantalla.
uniform vec4 color : source_color = vec4(0.125, 0.749, 1.0, 1.0);
uniform vec2 tam = vec2(1560.0, 720.0);
uniform float t = 0.0;
uniform float fuerza = 1.0;
float h(float x) { return fract(sin(x * 127.1) * 43758.5); }
void fragment() {
	vec2 p = UV * tam;
	float y = p.y + p.x * 0.10;
	vec3 o = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		float paso = i == 0 ? 11.0 : 29.0;
		float f = floor(y / paso), s = h(f + float(i) * 57.0);
		if (s < 0.42) continue;
		float v = 0.55 + 1.5 * h(f * 1.7 + 3.0);
		float l = 0.10 + 0.35 * h(f * 2.3 + 9.0);
		float x = fract(p.x / tam.x * 0.7 - t * v + h(f * 5.1));
		float tr = smoothstep(0.0, l, x) * (1.0 - smoothstep(l, l + 0.004, x));
		float g = abs(fract(y / paso) - 0.5) * paso;
		o += mix(color.rgb, vec3(1.0), 0.35 * s) * tr * tr * (1.0 - smoothstep(0.5, 1.6 + 1.2 * float(i), g)) * (i == 0 ? 0.4 : 0.75);
	}
	float centro = smoothstep(0.10, 0.52, abs(UV.y - 0.5) * 1.15 + abs(UV.x - 0.5) * 0.35);
	COLOR = vec4(o * fuerza * mix(0.25, 1.0, centro) * COLOR.a, 1.0);
}
