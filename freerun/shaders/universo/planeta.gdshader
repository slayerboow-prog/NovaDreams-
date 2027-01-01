shader_type canvas_item;
// Un mundo visto desde lejos: esfera con relieve, nubes, el filo de su atmósfera, el lado de noche y, si lo tiene, un anillo.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 hondo : source_color;
uniform vec3 tierra : source_color;
uniform vec3 alto : source_color;
uniform vec3 aire : source_color;
uniform float nubes = 0.4;
uniform float anillo = 0.0;
uniform float gira = 0.012;
uniform float vivo = 1.0;          // 0: solo un rumor (silueta) · 1: entero
uniform float elegido = 0.0;
const float R = 0.52;              // radio de la esfera dentro del recuadro (sobra sitio para el halo y el anillo)
const vec3 SOL = vec3(-0.78, -0.42, 0.34);
float az(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(az(i), az(i + vec3(1, 0, 0)), f.x), mix(az(i + vec3(0, 1, 0)), az(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(az(i + vec3(0, 0, 1)), az(i + vec3(1, 0, 1)), f.x), mix(az(i + vec3(0, 1, 1)), az(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float monte(vec3 p) {              // continentes, sierras y quebradas
	p += (n3(p * 1.7 + 4.0) - 0.5) * 1.1;
	return n3(p * 1.9) * 0.50 + n3(p * 4.3) * 0.26 + n3(p * 9.7) * 0.14 + n3(p * 21.0) * 0.07 + n3(p * 43.0) * 0.03;
}
float n2(vec2 p) { return texture(ruido, p).r; }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p) / R;
	vec4 c = vec4(0.0);
	float aa = fwidth(d) * 1.4;
	vec2 q = vec2(p.x * 0.94 + p.y * 0.34, (p.y * 0.94 - p.x * 0.34) * 3.6);       // el plano del anillo, tumbado
	float ra = length(q) / R;
	float an = anillo * smoothstep(1.34, 1.40, ra) * smoothstep(2.0, 1.86, ra) * (0.35 + 0.65 * n2(vec2(ra * 1.7, 0.3)));
	bool delante = q.y > 0.0;
	if (d < 1.0 + aa) {
		float z = sqrt(max(1.0 - d * d, 0.0));
		vec3 n = vec3(p / R, z);
		float a = 0.34;
		vec3 m = vec3(n.x * cos(a) - n.y * sin(a), n.x * sin(a) + n.y * cos(a), n.z);
		float gi = TIME * gira * 6.2832;
		vec3 g = vec3(m.x * cos(gi) + m.z * sin(gi), m.y, m.z * cos(gi) - m.x * sin(gi));
		float h = monte(g);
		float h2 = monte(g + vec3(-0.018, -0.014, 0.010));
		vec3 s = mix(hondo, tierra, smoothstep(0.44, 0.53, h));
		s = mix(s, alto, smoothstep(0.55, 0.72, h));
		s = mix(s, alto, smoothstep(0.80, 0.95, abs(m.y)) * 0.7);
		vec3 gn = vec3(g.x, g.y * 2.4, g.z);
		float nb = smoothstep(0.50, 0.72, n3(gn * 2.3 + vec3(TIME * 0.01, 0.0, 7.0) + n3(gn * 5.0) * 0.9) * 0.7 + n3(gn * 11.0) * 0.3) * nubes;
		s = mix(s, vec3(0.94, 0.95, 0.97), nb);
		float l = dot(n, normalize(SOL)) + (h - h2) * 4.5 * (1.0 - nb);
		float dia = smoothstep(-0.06, 0.70, l);
		float filo = pow(1.0 - z, 2.6);
		vec3 col = s * (0.022 + 1.55 * dia) + aire * filo * (0.10 + 1.0 * dia);
		float som = anillo * smoothstep(0.10, 0.0, abs(p.y + p.x * 0.36 - 0.10)) * 0.5;
		col *= 1.0 - som * dia;
		col = mix(aire * filo * 0.55 + vec3(0.02), col, vivo);
		c = vec4(col, smoothstep(1.0 + aa, 1.0 - aa, d));
	}
	float halo = exp(-max(d - 1.0, 0.0) * 9.0) * step(1.0, d) * (0.34 + 0.36 * elegido) * smoothstep(-0.9, 0.9, dot(normalize(p + 1e-4), normalize(SOL.xy)) + 0.35);
	c.rgb = mix(aire, c.rgb, c.a); c.a = max(c.a, halo);
	if (an > 0.0 && (delante || d > 1.0)) {
		float noche = smoothstep(-0.2, 0.5, dot(normalize(vec3(p, 0.25)), normalize(SOL))) * 0.8 + 0.2;
		c.rgb = mix(c.rgb, mix(aire, vec3(1.0), 0.45) * noche, an * 0.85); c.a = max(c.a, an * 0.85);
	}
	c.a *= smoothstep(1.0, 0.92, max(abs(p.x), abs(p.y)));
	COLOR = c;
}
