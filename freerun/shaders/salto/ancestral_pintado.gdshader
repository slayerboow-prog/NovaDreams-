shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;
// EL ANCESTRAL PINTADO, QUE SE MUEVE. Dos posturas seguidas de su gesto y, entre ellas, un campo de desplazamiento: la primera
// se deforma hacia la segunda (las manos, los codos y el pecho viajan de un sitio al otro) y a mitad de camino se funden.
// `paso` 0 = la primera tal cual · 1 = la segunda tal cual.
uniform sampler2D imagen_a : source_color, filter_linear, repeat_disable;
uniform sampler2D imagen_b : source_color, filter_linear, repeat_disable;
uniform sampler2D flujo : filter_linear, repeat_disable;
uniform float flujo_max = 0.0;
uniform float paso = 0.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec2 gema = vec2(0.56, 0.47);       // dónde están ahora el pecho y las manos: ahí late la luz
uniform vec2 mano_i = vec2(0.13, 0.70);
uniform vec2 mano_d = vec2(0.90, 0.61);
uniform float brillo = 0.92;
uniform float contraste = 1.2;

const vec2 CABEZA = vec2(0.50, 0.262);
const float ASPECTO = 1.451;

vec3 toma(sampler2D t, vec2 p) {
	vec2 d = smoothstep(vec2(0.0), vec2(0.012), p) * smoothstep(vec2(1.0), vec2(0.988), p);      // fuera del lienzo no hay nada
	return texture(t, clamp(p, vec2(0.0), vec2(1.0))).rgb * d.x * d.y;
}

void fragment() {
	vec2 f = (texture(flujo, UV).rg - 0.5) * 2.0 * flujo_max;
	vec3 ca = toma(imagen_a, UV - paso * f);
	vec3 cb = toma(imagen_b, UV + (1.0 - paso) * f);
	vec3 c = mix(ca, cb, smoothstep(0.32, 0.68, paso));

	// el cielo de alrededor titila
	float lum = dot(c, vec3(0.33));
	float tit = textureLod(ruido, UV * 5.0 + vec2(TIME * 0.02, -TIME * 0.013), 2.0).r;
	c *= 1.0 + (1.0 - smoothstep(0.05, 0.30, lum)) * (tit - 0.5) * 0.8;

	// las luces laten: la de la cabeza con sus rayos, la gema del pecho y las dos manos, allí donde estén
	vec3 oro = vec3(1.0, 0.82, 0.52);
	vec2 pc = (UV - CABEZA) * vec2(ASPECTO, 1.0);
	float rc = length(pc);
	float rayos = pow(texture(ruido, vec2(atan(pc.y, pc.x) * 0.9, TIME * 0.015)).r, 3.0) * exp(-rc * 5.0);
	c += oro * (exp(-rc * rc * 140.0) * (0.14 + 0.12 * sin(TIME * 1.1)) + rayos * 0.50);
	vec2 pg = (UV - gema) * vec2(ASPECTO, 1.0);
	c += vec3(0.75, 0.72, 1.0) * exp(-dot(pg, pg) * 500.0) * (0.12 + 0.12 * sin(TIME * 0.8 + 1.0));
	vec2 pi = (UV - mano_i) * vec2(ASPECTO, 1.0);
	vec2 pd = (UV - mano_d) * vec2(ASPECTO, 1.0);
	c += oro * (exp(-dot(pi, pi) * 420.0) * (0.10 + 0.08 * sin(TIME * 1.4 + 2.0)) + exp(-dot(pd, pd) * 420.0) * (0.10 + 0.08 * sin(TIME * 1.2 + 4.0)));

	// dónde se ve: la figura y su cielo, como una ventana al cosmos que se pierde hacia los bordes y hacia abajo
	lum = dot(c, vec3(0.33));
	vec2 e = (UV - vec2(0.5, 0.42)) / vec2(0.56, 0.52);
	float ventana = smoothstep(1.0, 0.5, length(e));
	float ancha = smoothstep(1.2, 0.75, length(e));
	float a = max(ventana * 0.92, smoothstep(0.10, 0.45, lum) * ancha);
	a *= smoothstep(0.0, 0.05, UV.x) * smoothstep(1.0, 0.95, UV.x) * smoothstep(0.0, 0.05, UV.y) * smoothstep(0.92, 0.78, UV.y);
	// el mundo aclara lo que dibuja (su curva de luz): se compensa para que los negros y el oro queden como en la pintura
	ALBEDO = pow(c, vec3(contraste)) * brillo;
	ALPHA = a;
}
