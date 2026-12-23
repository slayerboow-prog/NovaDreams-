shader_type canvas_item;
// Planta del terreno a partir de alturas: suelo a tu nivel gris azulado, lo más alto más claro, lo
// más bajo más oscuro, bordes de muro marcados y agua azul. Sin marco: se desvanece hacia fuera.
uniform sampler2D alturas : repeat_enable, filter_linear;
uniform vec3 jugador;
uniform float giro = 0.0;
uniform float lado = 80.0;
uniform float alcance = 34.0;
uniform float celdas = 80.0;
uniform float opacidad = 0.68;

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float d = length(q);
	float c = cos(giro), s = sin(giro);
	vec2 w = mat2(vec2(c, -s), vec2(s, c)) * q * alcance + jugador.xz;
	vec2 uv = w / lado;
	float e = 1.0 / celdas;
	vec2 m = texture(alturas, uv).rg;
	float hx = texture(alturas, uv + vec2(e, 0.0)).r - texture(alturas, uv - vec2(e, 0.0)).r;
	float hz = texture(alturas, uv + vec2(0.0, e)).r - texture(alturas, uv - vec2(0.0, e)).r;
	float h = m.r - jugador.y;
	vec3 col = mix(vec3(0.13, 0.19, 0.29), vec3(0.33, 0.42, 0.54), smoothstep(-4.0, 0.3, h));
	col = mix(col, vec3(0.66, 0.74, 0.84), smoothstep(0.4, 4.0, h));
	col = mix(col, vec3(0.86, 0.91, 0.97), smoothstep(4.0, 14.0, h));
	float borde = smoothstep(0.5, 2.2, length(vec2(hx, hz)));
	col = mix(col, vec3(0.04, 0.07, 0.13), borde * 0.55);
	col *= 1.0 + clamp((hx + hz) * -0.06, -0.12, 0.12);
	float agua = smoothstep(0.38, 0.48, m.g) * (1.0 - smoothstep(0.55, 0.75, m.g));
	col = mix(col, vec3(0.10, 0.45, 0.78), agua * 0.85);
	float vacio = 1.0 - smoothstep(0.26, 0.4, m.g);
	col = mix(col, vec3(0.03, 0.06, 0.12), vacio);
	float hay = smoothstep(0.0, 0.22, m.g);
	COLOR = vec4(col, opacidad * mix(0.35, 1.0, hay) * (1.0 - smoothstep(0.7, 1.0, d)));
}
