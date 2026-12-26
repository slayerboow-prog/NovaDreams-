// VOR · lo que comparten todas sus piezas: movimiento lento, brazos y manifestación.
uniform sampler2D hebras : filter_linear_mipmap, repeat_enable;   // R finas, G anchas, B ruido
uniform vec3 brazo_der = vec3(0.0);      // cuánto se desplaza la muñeca derecha (unidades de VOR)
uniform vec3 brazo_izq = vec3(0.0);
uniform vec3 codo_der = vec3(0.0);       // y cuánto se desplaza cada codo
uniform vec3 codo_izq = vec3(0.0);
uniform float forma : hint_range(0.0, 1.0) = 1.0;     // 0 no está, 1 materializado
uniform float energia = 1.0;             // intensidad general de su luz (late con el núcleo)
uniform float reloj = 0.0;
const vec3 NUCLEO = vec3(0.0, 63.0, 14.6);
const vec3 CABEZA = vec3(0.0, 100.0, 2.6);
const vec3 ORO = vec3(1.0, 0.62, 0.22);
const vec3 CREMA = vec3(1.0, 0.86, 0.62);

vec3 ola(vec3 p) {
	float t = reloj * 0.42;
	float a = mix(0.10, 2.3, smoothstep(80.0, -5.0, p.y));
	return vec3(sin(p.y * 0.085 - t * 1.3 + p.z * 0.05) + 0.4 * sin(p.y * 0.19 + p.x * 0.06 - t * 2.1),
		0.3 * sin(p.x * 0.07 + t),
		sin(p.y * 0.08 + p.x * 0.055 - t) + 0.4 * sin(p.x * 0.16 - t * 1.7)) * a;
}
// Bajo la cintura el manto cae sin fin: no hay pies ni suelo, se pierde en la oscuridad.
vec3 cae(vec3 p, float c) { float h = max(40.0 - p.y, 0.0); float s = h * h / (h + 14.0); s *= c; float t = reloj * 0.11;
	vec3 q = vec3(p.x * (1.0 + s * 0.030), p.y - s * 3.2, p.z * (1.0 + s * 0.014));
	return q + vec3(sin(q.y * 0.045 + t + p.x * 0.05), 0.0, sin(q.y * 0.038 - t + p.x * 0.09)) * s * 0.16; }
// w recorre el brazo: 0 hombro · 0,5 codo · 1 bocamanga (al 60 % del antebrazo). Los huesos no se estiran.
vec3 brazos(vec3 p, float w) {
	vec3 e = p.x < 0.0 ? codo_der : codo_izq, m = p.x < 0.0 ? brazo_der : brazo_izq;
	return w < 0.5 ? e * w * 2.0 : mix(e, m, (w * 2.0 - 1.0) * 0.6);
}
