shader_type spatial;
render_mode cull_disabled;
// Dentro de la boca del atleta: dientes de arriba (fijos al cráneo), de abajo y lengua (van con la mandíbula) y fondo.
// UV2.x: 0 dientes de arriba · 1 de abajo · 2 lengua · 3 fondo
uniform float hueco = 0.0;      // mm entre los labios
uniform float risa = 0.0;       // sonriendo o enseñando los dientes les da la luz aunque la boca abra poco
const vec3 QUIJADA = vec3(0.0, 1.800, 0.035);
varying float pieza;
void vertex() {
	pieza = UV2.x;
	if (UV2.x > 0.5 && UV2.x < 2.5) {
		float a = 0.001 * hueco / 0.135, c = cos(a), s = sin(a); vec3 r = VERTEX - QUIJADA;
		VERTEX = QUIJADA + vec3(r.x, r.y * c - r.z * s, r.y * s + r.z * c);
	}
}
void fragment() {
	float luz = max(mix(0.26, 0.74, smoothstep(0.0, 12.0, hueco)), 0.80 * clamp(risa, 0.0, 1.0));      // con la boca casi cerrada dentro no entra luz
	if (pieza < 1.5) {
		float abajo = step(0.5, pieza), v = mix(UV.y, 1.0 - UV.y, abajo);      // v: 0 encía → 1 filo
		float x = abs(UV.x - 0.5) * 2.0;
		float n = x * 7.0 * mix(1.0, 1.25, abajo) + 0.5, f = abs(fract(n) - 0.5);      // de los incisivos hacia las muelas
		float junta = smoothstep(0.47, 0.50, f) * smoothstep(0.15, 0.5, v);
		vec3 diente = mix(vec3(0.80, 0.76, 0.66), vec3(0.88, 0.86, 0.80), smoothstep(0.3, 1.0, v));
		diente *= 1.0 - 0.55 * junta;
		vec3 encia = vec3(0.50, 0.20, 0.21);
		float borde = 0.30 + 0.06 * cos(fract(n) * 6.2832);      // la encía hace su onda en cada diente
		ALBEDO = mix(encia, diente, smoothstep(borde - 0.03, borde + 0.03, v)) * mix(1.0, 0.42, smoothstep(0.35, 1.0, x)) * max(luz, 0.56 * abajo * smoothstep(3.0, 9.0, hueco));
		ROUGHNESS = mix(0.5, 0.22, smoothstep(borde, borde + 0.05, v));
		SPECULAR = 0.5;
	} else if (pieza < 2.5) {
		ALBEDO = vec3(0.50, 0.19, 0.20) * mix(0.35, 1.0, UV.y) * luz;
		ROUGHNESS = 0.72;
		SPECULAR = 0.18;      // mojada, pero sin espejo: reflejaba el cielo en azul
	} else {
		ALBEDO = vec3(0.045, 0.012, 0.016);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	}
}
// La boca es un hueco: la luz directa (el sol, un foco) casi no entra. Sin esto, a pleno sol los dientes salían blancos como
// una bombilla. Entra una parte pequeña, sin brillo duro, y nunca más que un tope.
void light() {
	float n = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += min(ATTENUATION * LIGHT_COLOR * n * 0.22, vec3(0.55));
}
