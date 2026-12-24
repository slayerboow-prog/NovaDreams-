shader_type canvas_item;
// Oscurecido cinematográfico: el juego queda detrás, azul y en penumbra, con luz bajo el emblema
// y grandes planos inclinados como los del menú de ORIGINS.
uniform vec2 tam = vec2(1560.0, 720.0);
uniform vec2 foco = vec2(780.0, 230.0);
uniform vec4 luz : source_color = vec4(0.03, 0.41, 0.91, 1.0);
uniform float n = 1.0;                 // 0..1 entra
uniform float t = 0.0;
void fragment() {
	vec2 p = UV * tam;
	float r = length((p - foco) * vec2(0.8, 1.0)) / tam.y;
	vec3 c = mix(vec3(0.045, 0.125, 0.29), vec3(0.012, 0.035, 0.085), smoothstep(0.0, 1.0, r));
	c += luz.rgb * exp(-r * r * 7.0) * 0.32;
	float d = p.x - p.y * 0.36;
	for (int i = 0; i < 3; i++) {
		float x = tam.x * (0.16 + 0.34 * float(i)) + 14.0 * sin(t * 0.25 + float(i));
		float b = smoothstep(x, x + 1.4, d);
		float ap = exp(-(d - x) / 230.0) * b;
		c += luz.rgb * ap * 0.075 + vec3(0.25, 0.5, 0.9) * exp(-abs(d - x) * 0.9) * 0.10;
	}
	float f = 0.975 - 0.10 * exp(-r * r * 3.0);
	COLOR = vec4(c, f * n * COLOR.a);
}
