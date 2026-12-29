shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// El suelo se hunde bajo el pie: hoyo con fondo falso (la vista se adentra en él), grietas que se abren con luz dentro y polvo claro en el borde.
uniform float hondo = 0.0;          // 0..1: cuánto se ha hundido
uniform float luz = 0.0;            // 0..1: brillo de las grietas
uniform float ver = 0.0;            // 0..1: se borra al final
uniform float semilla = 0.0;
uniform vec3 tinte : source_color = vec3(1.0, 0.72, 0.08);
uniform vec3 suelo : source_color = vec3(0.6, 0.595, 0.585);
varying vec3 ojo;
void vertex() {
	vec3 c = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	ojo = VERTEX - c;
	VERTEX -= normalize(ojo) * 0.16;         // un poco hacia la cámara, por su mismo rayo: no lo tapa una línea pintada o una junta del suelo
}
float azar(float n) { return fract(sin(n * 91.7 + semilla * 13.1) * 4375.85); }
float grietas(vec2 p, out float r) {
	r = length(p);
	float a = atan(p.y, p.x) / 6.28318 + 0.5;
	float d = 1.0;
	for (int i = 0; i < 9; i++) {
		float f = float(i);
		float an = (f + 0.75 * azar(f)) / 9.0;
		float qu = 0.022 * sin(r * 21.0 + f * 5.0) + 0.012 * sin(r * 47.0 + f * 9.0);       // quebrada
		float dd = abs(fract(a - an + qu * smoothstep(0.0, 0.3, r) + 0.5) - 0.5) * 6.28318 * r;
		float largo = mix(0.55, 0.98, azar(f + 20.0)) * mix(0.35, 1.0, hondo);
		d = min(d, dd + max(r - largo, 0.0) * 3.0 + r * 0.012);
	}
	return d;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec3 v = normalize(ojo);
	vec2 dentro = v.xz / max(-v.y, 0.28);
	float r;
	float g = grietas(p, r);
	float borde = 0.36 + 0.035 * sin(atan(p.y, p.x) * 7.0 + semilla) + 0.02 * sin(atan(p.y, p.x) * 13.0);
	float hoyo = 1.0 - smoothstep(borde - 0.03, borde, r);
	vec2 pf = p + dentro * 0.20 * hondo;                        // el fondo, más abajo que la boca
	float fondo = 1.0 - smoothstep(borde * 0.62, borde * 0.95, length(pf));
	float r2;
	float g2 = grietas(pf * 1.3, r2);
	float tira = 1.0 - smoothstep(0.010, 0.026, g);
	float brasa = 1.0 - smoothstep(0.0, 0.10, g);
	vec3 c = suelo * mix(0.30, 0.52, fondo) * (0.85 + 0.3 * step(0.5, fract(sin(dot(floor(pf * 9.0), vec2(12.9, 78.2))) * 437.5)));
	c = mix(c, suelo * 0.10, (1.0 - smoothstep(0.01, 0.035, g2)) * 0.8);
	c += tinte * luz * (1.0 - smoothstep(0.0, 0.09, g2)) * 1.3;
	float a = hoyo * 0.96 * hondo;
	c = mix(suelo * 0.12, c, hoyo);
	a = max(a, tira * 0.92 * step(0.02, hondo));
	c = mix(c, mix(tinte * 1.5, vec3(1.6), 0.35), max(tira, brasa * 0.55) * luz * (1.0 - hoyo * 0.5));
	a = max(a, brasa * luz * 0.55);
	float anillo = smoothstep(borde, borde + 0.02, r) * (1.0 - smoothstep(borde + 0.02, borde + 0.16, r));
	c = mix(c, suelo * 1.25, anillo * (1.0 - tira) * 0.6);
	a = max(a, anillo * 0.45 * hondo);
	ALBEDO = c;
	ALPHA = a * ver * (1.0 - smoothstep(0.93, 1.0, r));
}
