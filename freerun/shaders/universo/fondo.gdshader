shader_type canvas_item;
// El espacio del Atlas: negro azulado, una galaxia tumbada que gira muy despacio, polvo y estrellas de tres tamaños.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float aspecto = 2.1;
uniform float hondo = 1.0;          // 1: el mapa del universo · 0: fondo tranquilo para leer
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float astros(vec2 p, float k, float corte) {
	vec2 c = floor(p * k); vec2 f = fract(p * k) - 0.5;
	float r = h2(c);
	vec2 o = (vec2(h2(c + 7.3), h2(c + 3.1)) - 0.5) * 0.7;
	return step(corte, r) * smoothstep(0.10, 0.0, length(f - o)) * (0.5 + 0.5 * sin(TIME * (0.6 + r * 2.0) + r * 40.0) * 0.5 + 0.25);
}
void fragment() {
	vec2 p = (UV - vec2(0.46, 0.46)) * vec2(aspecto, 1.0);
	vec3 c = mix(vec3(0.010, 0.013, 0.026), vec3(0.022, 0.030, 0.056), smoothstep(1.2, 0.0, length(p)));
	vec2 q = vec2(p.x * 0.96 + p.y * 0.28, (p.y * 0.96 - p.x * 0.28) * 2.7);
	float r = length(q); float a = atan(q.y, q.x);
	float brazo = 0.5 + 0.5 * cos(a * 2.0 - log(r + 0.04) * 5.2 + TIME * 0.02);
	float n = texture(ruido, q * 0.55 + vec2(TIME * 0.0015, 0.0)).r * 0.6 + texture(ruido, q * 1.7).g * 0.4;
	float g = exp(-r * 2.1) * (0.22 + 0.95 * pow(brazo, 2.2)) * smoothstep(0.25, 0.80, n + 0.16);
	c += (mix(vec3(0.20, 0.24, 0.52), vec3(0.95, 0.56, 0.26), exp(-r * 4.2)) * g * 2.1 + vec3(1.0, 0.78, 0.50) * exp(-r * r * 30.0) * 0.50) * hondo;
	float polvo = smoothstep(0.46, 0.86, texture(ruido, UV * vec2(aspecto, 1.0) * 0.33 + 0.2).b);
	c += vec3(0.10, 0.06, 0.17) * polvo * (0.35 + 0.35 * hondo);
	vec2 e = UV * vec2(aspecto, 1.0);
	c += vec3(0.80, 0.87, 1.0) * (astros(e, 34.0, 0.86) * 0.9 + astros(e + 0.31, 70.0, 0.86) * 0.5 + astros(e + 0.77, 15.0, 0.94)) * (0.35 + 0.65 * hondo);
	COLOR = vec4(c * smoothstep(1.55, 0.35, length((UV - 0.5) * vec2(1.6, 1.3))), 1.0);
}
