shader_type sky;
// EL ENTRE: lo que hay entre dos mundos. Nebulosas que suben (se cae), estrellas, supernovas que estallan en bucle, una garganta
// de luz abajo que tira, y el estallido que provoca el juego (`nova` va de 0 a 1).
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D celdas : filter_linear_mipmap, repeat_enable;
uniform float nova = 0.0;
uniform vec3 tinte = vec3(1.0);        // cada caída, de un color
uniform float gira = 0.0;
uniform vec3 nova_d = vec3(0.35, -0.10, -1.0);
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec3 super(vec3 d, vec3 s, vec3 col, float fase, float ahora) {
	s = normalize(s);
	float a = acos(clamp(dot(d, s), -1.0, 1.0));
	float t = fract(ahora * 0.09 + fase);
	float anillo = exp(-pow((a - t * 0.60) * 24.0, 2.0)) * (1.0 - t) * 1.5 + exp(-pow((a - t * 0.34) * 30.0, 2.0)) * (1.0 - t) * 0.6;
	float nucleo = exp(-a * 34.0) * 3.5 + exp(-a * 7.0) * 0.45 * (1.0 - t * 0.6);
	vec3 px = normalize(cross(s, vec3(0.0, 1.0, 0.13))); vec3 py = cross(s, px);
	float an = atan(dot(d, py), dot(d, px));
	float rayos = (pow(abs(sin(an * 2.0 + fase * 20.0)), 60.0) + pow(abs(sin(an * 7.0 + fase * 9.0)), 30.0) * 0.4) * exp(-a * 8.0) * 1.3;
	return col * (anillo + nucleo + rayos);
}
void sky() {
	vec3 d = EYEDIR;
	d.xz = mat2(vec2(cos(gira), sin(gira)), vec2(-sin(gira), cos(gira))) * d.xz;
	float lado = 1.0 - smoothstep(0.80, 0.99, abs(d.y));                       // en los polos la proyección se pellizca: se apaga
	vec2 u = vec2(atan(d.x, d.z) / 6.28318, d.y * 0.5);
	float n1 = texture(ruido, u * vec2(2.0, 1.3) + vec2(TIME * 0.003, -TIME * 0.022)).r;
	float n2 = texture(celdas, u * vec2(3.0, 2.0) + vec2(0.0, -TIME * 0.05)).g;
	float n3 = texture(ruido, u * vec2(5.0, 3.0) + vec2(0.3, -TIME * 0.085)).b;
	vec3 c = vec3(0.010, 0.004, 0.030);
	c += vec3(0.40, 0.09, 0.72) * smoothstep(0.42, 0.85, n1) * 0.60 * lado;
	c += vec3(0.04, 0.42, 0.85) * smoothstep(0.55, 0.95, n1 * 0.5 + n3 * 0.6) * 0.50 * lado;
	c += vec3(1.0, 0.32, 0.62) * pow(smoothstep(0.45, 1.0, n2), 2.0) * 0.32 * smoothstep(0.30, 0.70, n1) * lado;
	vec3 q = d * 170.0; vec3 i = floor(q); float s = h(i.xy + i.z * 17.0);
	c += vec3(0.85, 0.90, 1.0) * step(0.9935, s) * smoothstep(0.5, 0.1, length(fract(q) - 0.5)) * (0.5 + s);
	float ab = clamp(-d.y, 0.0, 1.0);                                           // la garganta
	float rr = length(d.xz) / max(ab, 0.05);
	float brazo = sin(atan(d.x, d.z) * 3.0 + log(rr + 0.2) * 5.0 - TIME * 1.6) * 0.5 + 0.5;
	c += vec3(0.50, 0.26, 1.0) * pow(ab, 2.6) * (0.25 + brazo * 0.75) * 0.42 + vec3(1.0, 0.85, 1.0) * pow(ab, 30.0) * 0.35;
	c += vec3(0.10, 0.30, 0.60) * pow(clamp(d.y, 0.0, 1.0), 5.0) * 0.5;
	c *= tinte;         // por donde se ha entrado
	c += super(d, vec3(-0.80, 0.22, -0.50), vec3(1.0, 0.55, 0.25), 0.0, TIME);
	c += super(d, vec3(0.72, -0.18, -0.68), vec3(0.35, 0.70, 1.0), 0.37, TIME);
	c += super(d, vec3(0.25, 0.42, 0.87), vec3(1.0, 0.40, 0.80), 0.71, TIME);
	c += super(d, vec3(-0.45, -0.50, 0.74), vec3(0.70, 0.50, 1.0), 0.55, TIME);
	if (nova > 0.001) {
		float a2 = acos(clamp(dot(d, normalize(nova_d)), -1.0, 1.0));
		c += vec3(1.0, 0.90, 0.78) * (exp(-pow((a2 - nova * 1.7) * 8.0, 2.0)) * 3.0 + exp(-a2 * 4.0) * 2.5 + 0.25) * (1.0 - nova);
	}
	COLOR = c;
}
