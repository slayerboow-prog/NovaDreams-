shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Lo que se ve por el hueco: el mundo del otro lado, en directo (vista), tras un instante de espacio violeta; y el cristal que aún
// queda, agrietado, cerca del borde, que desvía lo que se ve a través de él.
// UV: posición (-1..1). UV2.x: 1 en el canto roto, 0 en el centro
uniform float t0 = -1.0;
uniform float abre = 1.0;
uniform sampler2D vista : source_color, filter_linear;
uniform float ve = 0.0;              // 0: espacio violeta · 1: el otro mundo
varying vec3 mira;
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2 h2(vec2 p) { return vec2(h(p), h(p + 17.3)); }
float v(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y); }
float fb(vec2 p) { return v(p) * 0.5 + v(p * 2.03 + 7.1) * 0.26 + v(p * 4.1 + 3.7) * 0.15 + v(p * 8.3 + 1.9) * 0.09; }
void vertex() { VERTEX.xy *= abre; mira = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 fondo(vec2 q, float t) {
	float l = length(q * vec2(1.15, 0.8)); float a = atan(q.y, q.x);
	vec3 c = mix(vec3(0.060, 0.016, 0.24), vec3(0.25, 0.085, 0.82), smoothstep(0.30, 0.66, fb(q * 2.3 + vec2(t * 0.10, -t * 0.06))));
	c = mix(c, vec3(0.74, 0.15, 0.80), smoothstep(0.50, 0.76, fb(q * 3.4 + vec2(-t * 0.08, 9.0 + t * 0.05))) * 0.7);
	c += vec3(0.42, 0.22, 0.95) * exp(-l * 5.0) * 0.8;
	for (int k = 0; k < 2; k++) {
		float s = (a / 6.28318 + 0.5) * (12.0 + float(k) * 9.0); float id = floor(s);
		float f = fract(s) - 0.5 + (h(vec2(id, 5.0 + float(k))) - 0.5) * 0.5;
		float w = h(vec2(id, float(k) + 2.0));
		float co = fract(t * (0.22 + w * 0.4) + w * 7.0) * 1.1;
		float la = smoothstep(co - 0.5, co, l) * smoothstep(co + 0.12, co + 0.02, l) * smoothstep(0.02, 0.12, l);
		vec3 cr = w > 0.80 ? vec3(1.0, 0.22, 0.50) : (w > 0.62 ? vec3(0.22, 0.45, 1.0) : vec3(0.98, 0.90, 1.0));
		c += cr * smoothstep(0.07, 0.0, abs(f) * (0.35 + 0.65 * smoothstep(0.0, 0.6, l))) * la * step(0.36, w) * 1.8;
	}
	vec2 g = q * 17.0; vec2 gi = floor(g);
	c += vec3(1.0, 0.86, 1.0) * step(0.93, h(gi + 0.5)) * smoothstep(0.24, 0.05, length(fract(g) - 0.5 - (h2(gi + 3.0) - 0.5) * 0.5)) * (0.55 + 0.45 * sin(t * 4.0 + h(gi) * 40.0)) * 1.6;
	return c;
}
void fragment() {
	float t = t0 >= 0.0 ? t0 : TIME;
	vec2 u = UV;
	vec3 mv = normalize(mira);
	vec2 par = -mv.xy / max(abs(mv.z), 0.3) * 0.16;
	// lunas rotas: celdas irregulares; las del borde siguen puestas y desvían lo que se ve
	float pa = atan(u.x, u.y) / 6.28318; float pr = length(u);
	vec2 p = vec2(pa * 26.0 + (v(u * 5.0) - 0.5) * 0.9, pow(pr, 0.8) * 3.4 + (v(u * 4.0 + 9.0) - 0.5) * 0.8); vec2 ip = floor(p); vec2 fp = fract(p);
	float d1 = 9.0; float d2 = 9.0; vec2 id = vec2(0.0); vec2 r1 = vec2(0.0); vec2 r2 = vec2(0.0);
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j)); vec2 o = h2(ip + g) * 0.9 + 0.05; vec2 r = g + o - fp; float d = dot(r, r);
		if (d < d1) { d2 = d1; r2 = r1; d1 = d; r1 = r; id = ip + g; } else if (d < d2) { d2 = d; r2 = r; }
	}
	float corte = dot(0.5 * (r1 + r2), normalize(r2 - r1));
	float queda = step(0.66 + 0.34 * h(id + 4.0), UV2.x + 0.05 * h(id));       // qué lunas no se han caído
	vec2 des = (h2(id + 9.0) - 0.5) * 0.42 * queda;
	vec3 c = fondo(u * 0.95 + par + des, t);
	if (ve > 0.001) {
		vec3 otro = texture(vista, clamp(SCREEN_UV + des * 0.05, vec2(0.002), vec2(0.998))).rgb;
		float l0 = length(u);
		float entra = smoothstep(0.0, 1.0, clamp(ve * 1.6 - l0 * 0.6, 0.0, 1.0));           // se abre del centro hacia fuera
		c = mix(c, otro, entra) + vec3(0.55, 0.30, 1.0) * (1.0 - ve) * ve * 2.2;
		c += vec3(0.30, 0.14, 0.80) * smoothstep(0.55, 1.0, UV2.x) * 0.35;
	}
	float ang = fract(h(id + 2.0) + dot(u, h2(id) - 0.5) * 1.6 + mv.x * 0.6);
	vec3 luna = c * 0.75 + mix(vec3(0.10, 0.09, 0.34), vec3(0.62, 0.68, 1.0), smoothstep(0.70, 0.98, ang)) * 0.42;
	c = mix(c, luna, queda);
	float gr = smoothstep(0.045, 0.0, corte);
	c += vec3(0.80, 0.84, 1.0) * gr * (queda * 0.55 + 0.20 * smoothstep(0.55, 0.95, UV2.x));
	c += vec3(0.92, 0.94, 1.0) * smoothstep(0.972, 1.0, UV2.x) * 0.75;
	ALBEDO = c;
}
