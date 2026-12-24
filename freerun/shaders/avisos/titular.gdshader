shader_type canvas_item;
// Letra con volumen: degradado metálico con línea de horizonte y destello. Los trazos oscuros
// (contorno y canto) llegan con rojo < 0,3 y se quedan como están.
uniform vec4 alto : source_color = vec4(1.0);
uniform vec4 medio : source_color = vec4(0.96, 0.97, 1.0, 1.0);
uniform vec4 bajo : source_color = vec4(0.55, 0.72, 0.95, 1.0);
uniform float y0 = 0.0;
uniform float y1 = 60.0;
uniform float ancho = 400.0;
uniform float barrido = -1.0;
varying vec2 p;
void vertex() { p = VERTEX; }
void fragment() {
	vec4 c = COLOR;
	if (c.r > 0.3) {
		float v = clamp((p.y - y0) / (y1 - y0), 0.0, 1.0);
		vec3 g = mix(mix(alto.rgb, medio.rgb, v / 0.52), mix(bajo.rgb, medio.rgb, 0.22 + smoothstep(0.52, 1.0, v) * 0.6), smoothstep(0.50, 0.545, v));
		float b = (p.x + (p.y - y0) * 0.4 - mix(-0.2, 1.3, barrido) * ancho) / 46.0;
		g += (exp(-b * b) + 0.5 * exp(-pow(b + 1.8, 2.0) * 8.0)) * step(0.0, barrido) * 0.85;
		c.rgb = g;
	}
	COLOR = c;
}
