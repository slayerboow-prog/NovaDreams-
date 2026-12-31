// CARA DEL ATLETA (el de todos). No lleva huesos en la cara: mandíbula, labios, párpados y cejas se mueven aquí, por la
// posición de cada vértice con la cabeza en reposo (m). a_reposo / de_reposo los pone AtletaMirada con la cabeza de cada fotograma.
uniform mat4 a_reposo = mat4(1.0);
uniform mat4 de_reposo = mat4(1.0);
uniform float hay_cara = 0.0;
uniform float parpadeo = 0.0;        // 0 abierto · 1 cerrado
uniform vec3 cara = vec3(0.0);       // x sonrisa · y cejas arriba · z ceño
uniform vec4 cara2 = vec4(0.0);      // x comisuras abajo · y cejas arriba por dentro (pena, miedo) · z una ceja sube y la otra baja · w el labio de arriba sube y la nariz se arruga
uniform float abre_ojo = 0.0;        // ojos muy abiertos
uniform vec4 gen = vec4(0.0);        // x mm entre los labios · y sonrisa 0..1 · z morro (o, u) 0..1 · w labios apretados
const vec3 QUIJADA = vec3(0.0, 1.800, 0.035);      // por donde gira la mandíbula (delante de la oreja)
float _cg(float x, float s) { return exp(-x * x / (s * s)); }
float cara_costura(float ax) { return 1.7520 - 1.6 * ax * ax; }      // por dónde se tocan los labios
// cuánto va cada punto con la mandíbula (n: normal en reposo; en la costura, lo que mira arriba es labio de abajo)
float cara_mand(vec3 o, vec3 n) {
	float ax = abs(o.x), cs = cara_costura(ax), dy = cs - o.y;
	float t = mix(0.0012, 0.016, smoothstep(0.024, 0.036, ax));
	float m = smoothstep(0.0, 2.0 * t, dy - 0.75 * max(ax - 0.027, 0.0) + 0.0012);
	float cerca = (1.0 - smoothstep(0.0008, 0.0026, abs(dy))) * (1.0 - smoothstep(0.026, 0.030, ax));
	m = mix(m, step(0.0, n.y), cerca);
	m = mix(m, 0.45, smoothstep(0.013, 0.028, ax) * _cg(dy, 0.007) * (1.0 - smoothstep(0.030, 0.040, ax)));      // en la comisura los dos labios bajan a medias y se juntan: la boca abre en óvalo
	m *= 1.0 - smoothstep(0.050, 0.078, ax);
	m *= smoothstep(0.02, 0.07, o.z);
	return m * smoothstep(1.668, 1.700, o.y + 0.35 * (o.z - 0.12));
}
vec3 cara_quijada(vec3 o, float mm) {      // el punto, girado con la mandíbula abierta `mm`
	float a = 0.001 * mm / 0.135, c = cos(a), s = sin(a); vec3 r = o - QUIJADA;
	return QUIJADA + vec3(r.x, r.y * c - r.z * s, r.y * s + r.z * c);
}
// lo que se mueve el punto `o` (reposo)
vec3 cara_gen(vec3 o, vec3 n) {
	vec3 d = vec3(0.0);
	if (o.y < 1.655 || o.y > 1.90 || o.z < 0.02) { return d; }
	float ax = abs(o.x), sx = sign(o.x), cs = cara_costura(ax);
	float m = cara_mand(o, n);
	d += m * (cara_quijada(o, gen.x) - o);
	float labio = (1.0 - smoothstep(0.022, 0.034, ax)) * _cg(o.y - cs, 0.011) * smoothstep(0.13, 0.15, o.z);
	d.y += 0.00016 * gen.x * labio * (1.0 - m);                      // el de arriba también se despega
	float co = _cg(ax - 0.028, 0.015) * _cg(o.y - 1.7505, 0.013) * smoothstep(0.10, 0.14, o.z);
	float s = clamp(max(gen.y, cara.x), 0.0, 1.2), mo = clamp(gen.z, 0.0, 1.2);
	d += s * co * vec3(sx * 0.0074, 0.0054, -0.0050);                 // sonrisa: las comisuras van afuera, arriba y atrás
	d += s * _cg(ax - 0.043, 0.016) * _cg(o.y - 1.790, 0.014) * vec3(0.0, 0.0016, 0.0022);      // y sube el pómulo
	d.z -= 0.0012 * s * labio;
	d += cara2.x * co * vec3(sx * 0.0012, -0.0066, -0.0014);          // pena, asco: las comisuras caen
	d.y += cara2.x * 0.0020 * labio * m * (1.0 - smoothstep(0.0, 0.016, ax));      // y el labio de abajo empuja por el centro
	float arr = labio * (1.0 - m);
	d += cara2.w * arr * vec3(0.0, 0.0040, 0.0012);                   // el labio de arriba sube y enseña los dientes
	d += cara2.w * _cg(ax - 0.019, 0.010) * _cg(o.y - 1.789, 0.011) * smoothstep(0.12, 0.15, o.z) * vec3(0.0, 0.0030, 0.0006);      // aletas de la nariz arriba
	d.x -= sx * 0.0065 * mo * co * smoothstep(0.0, 0.006, ax);        // morro: comisuras adentro y labios adelante
	d.z += 0.0042 * mo * labio;
	d.z -= 0.0010 * gen.w * labio;
	// párpados
	float u = (ax - 0.0318) / 0.0195;
	if (abs(u) < 1.25 && o.y > 1.810 && o.y < 1.850 && o.z > 0.12) {
		float ar = max(1.0 - u * u, 0.0), alto = o.y - 1.8255, lado = smoothstep(1.2, 0.85, abs(u));
		float wu = smoothstep(0.0, 0.0022, alto) * (1.0 - smoothstep(0.0048, 0.0165, alto)) * lado;
		d.y -= wu * 0.0068 * ar * parpadeo;
		d.y += wu * 0.0030 * ar * abre_ojo * (1.0 - parpadeo);        // el párpado de arriba se recoge
		d.z += wu * 0.0045 * parpadeo * (1.0 - parpadeo) * ar;       // rodea el ojo: a media bajada es donde más sale
		float wl = smoothstep(0.0, 0.002, -alto) * (1.0 - smoothstep(0.004, 0.010, -alto)) * lado;
		d.y += wl * 0.0006 * parpadeo;
		d.y -= wl * 0.0010 * abre_ojo * (1.0 - parpadeo);
		d.y += wl * 0.0012 * clamp(max(gen.y, cara.x), 0.0, 1.2) * ar;      // al sonreír el pómulo sube el párpado de abajo
	}
	// cejas
	float wb = smoothstep(1.829, 1.836, o.y) * (1.0 - smoothstep(1.850, 1.875, o.y)) * smoothstep(0.004, 0.012, ax) * (1.0 - smoothstep(0.060, 0.075, ax)) * smoothstep(0.11, 0.13, o.z);
	d.y += wb * 0.0058 * cara.y * mix(0.75, 1.0, smoothstep(0.02, 0.05, ax));
	d += wb * cara.z * _cg(ax - 0.014, 0.014) * vec3(-sx * 0.0042, -0.0046, 0.0012);
	d.y -= wb * cara.z * 0.0016;
	d.y += wb * cara2.y * (_cg(ax - 0.011, 0.012) * 0.0082 - smoothstep(0.030, 0.058, ax) * 0.0026);      // pena: sube por dentro y cae por fuera
	d.y += wb * cara2.z * sx * 0.0052;
	return d;
}
