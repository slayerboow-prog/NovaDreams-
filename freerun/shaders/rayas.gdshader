shader_type canvas_item;
render_mode blend_add, unshaded;
// Rayas de velocidad: agujas de luz que salen de los bordes hacia fuera y dejan libre el centro, donde va el atleta.
uniform float fuerza = 0.0;
uniform float t = 0.0;
uniform vec3 tinte : source_color = vec3(0.75, 0.88, 1.0);
float h(float n) { return fract(sin(n * 91.7) * 43758.5453); }
void fragment() {
	vec2 p = UV - vec2(0.5, 0.52);
	p.x *= 1.7;
	float r = length(p);
	float a = atan(p.y, p.x) * 22.0;
	float i = floor(a);
	float az = h(i);
	float fino = smoothstep(0.5, 0.0, abs(fract(a) - 0.5) / (0.10 + 0.25 * r));
	float corre = fract(az * 7.0 + t * (2.6 + 2.0 * h(i + 3.0)));
	float largo = smoothstep(0.0, 0.25, corre) * (1.0 - smoothstep(0.55, 1.0, corre));
	float zona = smoothstep(0.42 + 0.2 * az, 0.95, r);
	COLOR = vec4(tinte, fino * largo * zona * step(0.42, az) * fuerza * 0.75);
}
