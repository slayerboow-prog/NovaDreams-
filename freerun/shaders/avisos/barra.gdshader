shader_type canvas_item;
// Barra de progreso: canal hundido, energía por tramos y cabeza encendida.
uniform vec2 tam = vec2(300.0, 14.0);
uniform float valor = 0.5;
uniform float previo = 0.0;           // lo que ya había (más apagado)
uniform float tramos = 20.0;
uniform float t = 0.0;
uniform float pulso = 0.0;
uniform vec4 color : source_color = vec4(0.125, 0.749, 1.0, 1.0);
void fragment() {
	vec2 p = UV * tam;
	float x = (p.x - (tam.y - p.y) * 0.45) / (tam.x - tam.y * 0.45);
	float px = 1.2 / tam.x;
	float den = smoothstep(-px, px, x + 0.0) * (1.0 - smoothstep(1.0 - px, 1.0 + px, x + tam.y * 0.45 / tam.x * 0.0));
	float y = UV.y;
	vec3 o = mix(vec3(0.010, 0.030, 0.072), vec3(0.05, 0.105, 0.20), y);
	float bor = step(y, 1.4 / tam.y) * 0.0 + smoothstep(1.0 - 1.6 / tam.y, 1.0, y) * 0.35;
	o += bor * vec3(0.5, 0.65, 0.9);
	float se = smoothstep(0.0, 0.06, abs(fract(x * tramos + 0.0) - 0.0)) ;
	float ju = smoothstep(0.0, 3.0 / tam.x * tramos, min(fract(x * tramos), 1.0 - fract(x * tramos)));
	float ll = 1.0 - smoothstep(valor - px, valor + px, x);
	vec3 c = mix(color.rgb * 0.42, color.rgb, smoothstep(0.0, max(valor, 0.001), x) * 0.75 + 0.25);
	c *= x < previo ? 0.72 : 1.0;
	c += vec3(0.55) * smoothstep(0.42, 0.12, y) * 0.55;                       // brillo de cristal
	c += color.rgb * 0.35 * pow(0.5 + 0.5 * sin((x * tam.x * 0.045) - t * 7.0), 8.0);
	float cab = exp(-max(valor - x, 0.0) * tam.x / 12.0) * ll;
	c += vec3(1.0) * cab * (0.75 + pulso);
	c += pulso * 0.35;
	o = mix(o, c, ll * mix(0.55, 1.0, ju) * step(y, 1.0 - 1.4 / tam.y) * step(1.4 / tam.y, y));
	o = mix(o * 0.55, o, mix(0.6, 1.0, ju));
	COLOR = vec4(o, den * COLOR.a);
}
