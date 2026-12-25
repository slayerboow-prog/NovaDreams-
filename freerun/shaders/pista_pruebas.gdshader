shader_type spatial;
render_mode cull_back;
// Suelo de la zona de pruebas: caucho oscuro con cuadrícula métrica, calle de salida y ángulos de 45°, 90° y 180°.
varying vec3 w;
void vertex() { w = VERTEX; }
float raya(float d, float ancho) { float p = fwidth(d); return 1.0 - smoothstep(ancho - p, ancho + p, abs(d)); }
float ruido(vec2 p) { return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 p = w.xz;
	float lejos = length(p);
	vec3 c = mix(vec3(0.040, 0.052, 0.075), vec3(0.055, 0.070, 0.098), ruido(p * 60.0) * (1.0 - smoothstep(4.0, 18.0, length((VIEW_MATRIX * MODEL_MATRIX * vec4(w, 1.0)).xyz))));
	vec2 m = abs(fract(p + 0.5) - 0.5);
	vec2 m5 = abs(fract(p / 5.0 + 0.5) - 0.5) * 5.0;
	float fino = max(raya(m.x, 0.008), raya(m.y, 0.008)) * (1.0 - smoothstep(12.0, 40.0, length(fwidth(p)) * 900.0));
	c = mix(c, vec3(0.16, 0.21, 0.30), fino * 0.55);
	c = mix(c, vec3(0.03, 0.30, 0.62), max(raya(m5.x, 0.022), raya(m5.y, 0.022)) * 0.8);
	float calle = max(raya(p.x - 1.1, 0.04), raya(p.x + 1.1, 0.04)) * step(abs(p.y), 40.0);
	calle = max(calle, max(raya(p.y - 1.1, 0.04), raya(p.y + 1.1, 0.04)) * step(abs(p.x), 40.0));
	c = mix(c, vec3(0.80, 0.84, 0.92), calle);
	float diag = min(abs(p.x - p.y), abs(p.x + p.y)) * 0.7071;
	c = mix(c, vec3(0.05, 0.55, 0.95), raya(diag, 0.03) * step(lejos, 20.0) * step(0.5, fract(lejos)));
	c = mix(c, vec3(1.0, 0.70, 0.02), max(raya(lejos - 1.6, 0.05), raya(lejos - 0.10, 0.06)));
	ALBEDO = c;
	ROUGHNESS = 0.82;
	SPECULAR = 0.25;
}
