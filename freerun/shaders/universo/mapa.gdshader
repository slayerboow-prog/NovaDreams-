shader_type canvas_item;
// El mapa pintado de una región, vivo: el agua se mueve, pasan nubes y su sombra, y el haz del Templo late.
uniform sampler2D mapa : source_color, filter_linear_mipmap;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec2 o = vec2(0.0);          // trozo que se ve (0..1)
uniform vec2 t = vec2(1.0);
uniform vec2 haz = vec2(0.5, 0.1);
float nn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453); return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y); }
float fb(vec2 p) { return nn(p) * 0.5 + nn(p * 2.1 + 3.0) * 0.27 + nn(p * 4.3 + 7.0) * 0.15 + nn(p * 8.9) * 0.08; }
void fragment() {
	vec2 q = o + UV * t;
	vec3 a = texture(mapa, q).rgb;
	float mar = smoothstep(0.10, 0.24, a.b - a.r) * smoothstep(0.50, 0.30, a.r);
	vec2 w = vec2(nn(q * vec2(190.0, 330.0) + TIME * vec2(0.5, 0.9)), nn(q * vec2(210.0, 300.0) - TIME * vec2(0.7, 0.4))) - 0.5;
	a = mix(a, texture(mapa, q + w * 0.0009).rgb * (1.0 + w.x * w.y * 0.9), mar);
	vec2 v = q * vec2(3.2, 2.3) + vec2(TIME * 0.006, 0.0);
	a *= 1.0 - 0.13 * smoothstep(0.52, 0.72, fb(v + vec2(0.05, 0.09)));
	float borde = smoothstep(0.34, 0.62, length((q - vec2(0.5, 0.56)) * vec2(1.0, 1.15)));
	float n = smoothstep(0.50, 0.80, fb(v * 1.3 + 4.0)) * borde;
	a = mix(a, vec3(0.80, 0.83, 0.88), n * 0.40);
	float d = abs(q.x - haz.x);
	a += vec3(1.0, 0.60, 0.25) * exp(-d * 260.0) * smoothstep(haz.y + 0.01, haz.y - 0.02, q.y) * (0.10 + 0.10 * sin(TIME * 2.1) + 0.05 * sin(TIME * 5.3));
	COLOR = vec4(a, 1.0);
}
