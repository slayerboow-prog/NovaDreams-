shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// El Ancestral, pintado y vivo: la ilustración con relieve (cada plano se mueve según su profundidad),
// las galaxias girando, los velos cayendo, las estrellas titilando y las luces latiendo.
uniform sampler2D pintura : source_color, filter_linear, repeat_disable;
uniform sampler2D fondo : filter_linear, repeat_disable;       // profundidad: blanco, cerca
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec2 mira = vec2(0.0);          // dónde está quien mira, de lado y de alto
uniform float avance = 0.0;             // cuánto se ha acercado (0..1)
uniform float relieve = 0.005;
uniform float espejo = 0.0;             // 1: la imagen en espejo
// otra postura, que se funde con la primera: `mezcla` 0 = pintura, 1 = pintura_b. `rel_*`: lo estrecha que es cada imagen respecto
// al cuadro (1 = lo llena); `principal_*`: 1 si es la ilustración grande (con su relieve y sus luces), 0 si es un recorte
uniform sampler2D pintura_b : source_color, filter_linear, repeat_disable;
uniform float mezcla = 0.0;
uniform float rel_a = 1.0;
uniform float rel_b = 1.0;
uniform float principal_a = 1.0;
uniform float principal_b = 1.0;
uniform float brillo = 0.92;
uniform float contraste = 1.2;

const vec2 PECHO = vec2(0.545, 0.340);
const vec2 GALAXIA = vec2(0.205, 0.202);
const vec2 ASTRO = vec2(0.818, 0.340);
const vec2 CABEZA = vec2(0.502, 0.137);
const vec2 PUERTA = vec2(0.514, 0.772);
const float ASPECTO = 1.777;

void vertex() {
	UV.x = mix(UV.x, 1.0 - UV.x, espejo);
}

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
// una imagen más estrecha que el cuadro va centrada, sin estirar; fuera de ella no hay nada
vec4 encaja(sampler2D t, vec2 uv, float rel) {
	float x = (uv.x - 0.5) / rel + 0.5;
	float dentro = smoothstep(0.0, 0.06, x) * smoothstep(1.0, 0.94, x);
	return vec4(texture(t, vec2(clamp(x, 0.0, 1.0), uv.y)).rgb, dentro);
}

vec4 toma(vec2 uv) {
	vec4 a = encaja(pintura, uv, rel_a);
	vec4 b = encaja(pintura_b, uv, rel_b);
	return mix(vec4(a.rgb * a.a, a.a), vec4(b.rgb * b.a, b.a), mezcla);
}

void fragment() {
	vec2 uv = UV;
	// el relieve: lo cercano se desplaza más que lo lejano, con quien mira y con un vaivén muy lento
	// el relieve, apenas: solo cuando quien mira se desplaza, y muy poco. Sin vaivén propio, que es lo que la hacía temblar
	vec2 vaiven = mira * 0.25;
	float prin = mix(principal_a, principal_b, mezcla);
	float d = mix(0.40, texture(fondo, uv).r, prin);
	for (int i = 0; i < 3; i++) {
		vec2 q = uv - (d - 0.40) * relieve * vaiven;
		q = vec2(0.5, 0.45) + (q - vec2(0.5, 0.45)) * (1.0 - (d - 0.40) * 0.02 * avance);
		d = mix(0.40, texture(fondo, q).r, prin);
	}
	vec2 p = UV - (d - 0.40) * relieve * vaiven;
	p = vec2(0.5, 0.45) + (p - vec2(0.5, 0.45)) * (1.0 - (d - 0.40) * 0.02 * avance);

	vec4 pint = toma(p);
	vec3 c = pint.rgb;

	// el cielo de detrás respira: las estrellas y las nebulosas titilan
	float lejos = (1.0 - smoothstep(0.04, 0.16, d)) * prin;
	float tit = textureLod(ruido, p * 5.0 + vec2(TIME * 0.02, -TIME * 0.013), 2.0).r;
	c *= 1.0 + lejos * (tit - 0.5) * 0.9;

	// las luces laten: la de la cabeza con sus rayos, el pecho, el astro y la puerta
	vec2 pc = (p - CABEZA) * vec2(ASPECTO, 1.0);
	float rc = length(pc);
	float rayos = pow(texture(ruido, vec2(atan(pc.y, pc.x) * 0.9, TIME * 0.015)).r, 3.0) * exp(-rc * 5.0);
	vec3 oro = vec3(1.0, 0.82, 0.52) * prin;
	c += oro * (exp(-rc * rc * 140.0) * (0.16 + 0.14 * sin(TIME * 1.1)) + rayos * 0.55);
	vec2 pp = (p - PECHO) * vec2(ASPECTO, 1.0);
	c += prin * vec3(0.75, 0.72, 1.0) * exp(-dot(pp, pp) * 700.0) * (0.14 + 0.14 * sin(TIME * 0.8 + 1.0));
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
	float a = max(max(ventana * 0.90, smoothstep(0.10, 0.22, d) * smoothstep(0.0, 0.2, ancha) * prin), smoothstep(0.10, 0.45, lum) * ancha);
	a *= pint.a;
	a *= smoothstep(0.0, 0.07, UV.x) * smoothstep(1.0, 0.93, UV.x) * smoothstep(0.0, 0.06, UV.y) * smoothstep(0.90, 0.78, UV.y);
	// el mundo aclara lo que dibuja (su curva de luz): se compensa para que los negros y el oro queden como en la pintura
	ALBEDO = pow(c, vec3(contraste)) * brillo;
	ALPHA = a;
}
