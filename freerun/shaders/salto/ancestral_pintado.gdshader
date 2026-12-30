shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// El Ancestral, pintado y vivo: la ilustración con relieve (cada plano se mueve según su profundidad),
// las galaxias girando, los velos cayendo, las estrellas titilando y las luces latiendo.
uniform sampler2D pintura : source_color, filter_linear, repeat_disable;
uniform sampler2D fondo : filter_linear, repeat_disable;       // profundidad: blanco, cerca
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec2 mira = vec2(0.0);          // dónde está quien mira, de lado y de alto
uniform float avance = 0.0;             // cuánto se ha acercado (0..1)
uniform float relieve = 0.016;
uniform float brillo = 0.92;
uniform float contraste = 1.2;

const vec2 PECHO = vec2(0.545, 0.340);
const vec2 GALAXIA = vec2(0.205, 0.202);
const vec2 ASTRO = vec2(0.818, 0.340);
const vec2 CABEZA = vec2(0.502, 0.137);
const vec2 PUERTA = vec2(0.514, 0.772);
const float ASPECTO = 1.777;

vec2 gira(vec2 uv, vec2 c, vec2 semi, float ang) {
	vec2 p = (uv - c) / semi;
	float s = sin(ang);
	float co = cos(ang);
	return c + vec2(p.x * co - p.y * s, p.x * s + p.y * co) * semi;
}

float cerca(vec2 uv, vec2 c, vec2 semi) {
	return smoothstep(1.0, 0.15, length((uv - c) / semi));
}

// la pintura, con lo que se mueve dentro de ella en la fase `f` (0..1) de su ciclo
vec3 toma(vec2 uv, float f, float vel, float prof) {
	float k = f - 0.5;
	// los velos: la tela clara cae despacio, como agua
	vec3 base = texture(pintura, uv).rgb;
	float claro = smoothstep(0.30, 0.75, dot(base, vec3(0.33)));
	float tela = claro * smoothstep(0.30, 0.42, uv.y) * smoothstep(0.12, 0.3, prof);
	float n = texture(ruido, uv * 2.5).r - 0.5;
	uv += vec2(n * 0.35, -1.0) * k * 0.030 * tela;
	// las galaxias giran: la del pecho de frente, la de la mano tumbada
	uv = gira(uv, PECHO, vec2(0.050, 0.050 * ASPECTO), cerca(uv, PECHO, vec2(0.050, 0.050 * ASPECTO)) * k * 2.2);
	uv = gira(uv, GALAXIA, vec2(0.100, 0.072), cerca(uv, GALAXIA, vec2(0.100, 0.072)) * k * 1.8);
	uv = gira(uv, ASTRO, vec2(0.085, 0.045), cerca(uv, ASTRO, vec2(0.085, 0.045)) * k * -1.2 * smoothstep(0.2, 0.5, length((uv - ASTRO) / vec2(0.085, 0.045))));
	return texture(pintura, uv).rgb;
}

void fragment() {
	vec2 uv = UV;
	// el relieve: lo cercano se desplaza más que lo lejano, con quien mira y con un vaivén muy lento
	vec2 vaiven = mira + vec2(sin(TIME * 0.23), cos(TIME * 0.17) * 0.6) * 0.45;
	float d = texture(fondo, uv).r;
	for (int i = 0; i < 3; i++) {
		vec2 q = uv - (d - 0.40) * relieve * vaiven;
		q = vec2(0.5, 0.45) + (q - vec2(0.5, 0.45)) * (1.0 - (d - 0.40) * 0.10 * avance);
		d = texture(fondo, q).r;
	}
	vec2 p = UV - (d - 0.40) * relieve * vaiven;
	p = vec2(0.5, 0.45) + (p - vec2(0.5, 0.45)) * (1.0 - (d - 0.40) * 0.10 * avance);

	float t = TIME * 0.11;
	float f1 = fract(t);
	float f2 = fract(t + 0.5);
	vec3 c = mix(toma(p, f1, 1.0, d), toma(p, f2, 1.0, d), abs(f1 * 2.0 - 1.0));

	// el cielo de detrás respira: las estrellas y las nebulosas titilan
	float lejos = 1.0 - smoothstep(0.04, 0.16, d);
	float tit = textureLod(ruido, p * 5.0 + vec2(TIME * 0.02, -TIME * 0.013), 2.0).r;
	c *= 1.0 + lejos * (tit - 0.5) * 0.9;

	// las luces laten: la de la cabeza con sus rayos, el pecho, el astro y la puerta
	vec2 pc = (p - CABEZA) * vec2(ASPECTO, 1.0);
	float rc = length(pc);
	float rayos = pow(texture(ruido, vec2(atan(pc.y, pc.x) * 0.9, TIME * 0.015)).r, 3.0) * exp(-rc * 5.0);
	vec3 oro = vec3(1.0, 0.82, 0.52);
	c += oro * (exp(-rc * rc * 140.0) * (0.16 + 0.14 * sin(TIME * 1.1)) + rayos * 0.55);
	vec2 pp = (p - PECHO) * vec2(ASPECTO, 1.0);
	c += vec3(0.75, 0.72, 1.0) * exp(-dot(pp, pp) * 700.0) * (0.14 + 0.14 * sin(TIME * 0.8 + 1.0));
	vec2 pa = (p - ASTRO) * vec2(ASPECTO, 1.0);
	c += oro * exp(-dot(pa, pa) * 320.0) * (0.14 + 0.14 * sin(TIME * 1.4 + 2.0));
	vec2 pg = (p - GALAXIA) * vec2(ASPECTO, 1.0);
	c += oro * exp(-dot(pg, pg) * 800.0) * (0.14 + 0.14 * sin(TIME * 0.9 + 4.0));
	vec2 pu = (p - PUERTA) * vec2(ASPECTO, 1.0);
	c += oro * exp(-dot(pu, pu) * 1100.0) * (0.18 + 0.18 * sin(TIME * 1.7));

	// dónde se ve: la figura entera, su cielo alrededor como una ventana al cosmos, y todo lo que da luz
	float lum = dot(c, vec3(0.33));
	float ventana = smoothstep(1.0, 0.45, length((UV - vec2(0.5, 0.40)) / vec2(0.50, 0.46)));
	float ancha = smoothstep(1.18, 0.72, length((UV - vec2(0.5, 0.40)) / vec2(0.50, 0.46)));
	float a = max(max(ventana * 0.90, smoothstep(0.10, 0.22, d) * smoothstep(0.0, 0.2, ancha)), smoothstep(0.10, 0.45, lum) * ancha);
	a *= smoothstep(0.0, 0.07, UV.x) * smoothstep(1.0, 0.93, UV.x) * smoothstep(0.0, 0.06, UV.y) * smoothstep(0.90, 0.78, UV.y);
	// el mundo aclara lo que dibuja (su curva de luz): se compensa para que los negros y el oro queden como en la pintura
	ALBEDO = pow(c, vec3(contraste)) * brillo;
	ALPHA = a;
}
