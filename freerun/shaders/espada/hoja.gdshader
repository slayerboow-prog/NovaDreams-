shader_type spatial;
// LA ESPADA DE LAS DOS MATERIAS: metal oscuro forjado, filo de oro viejo en una hoja y de violeta en la otra, y una veta de energía en medio.
// COLOR: r filo · g adorno de oro · b veta de energía · a qué mitad (0 ancestral, 1 oscura) · UV2.x altura por la espada (0 pomo, 1 punta)
render_mode cull_disabled, fog_disabled, diffuse_burley, specular_schlick_ggx;
uniform float aparece = 1.0;               // se forma de luz desde la empuñadura
uniform float carga = 0.0;                 // 0..1: se enciende al cortar
uniform vec3 luz_a : source_color = vec3(1.0, 0.62, 0.20);
uniform vec3 luz_b : source_color = vec3(0.58, 0.26, 1.0);
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 sitio;
void vertex() { sitio = VERTEX; }
void fragment() {
	float h = UV2.x; vec4 m = COLOR;
	float n = texture(ruido, sitio.xy * vec2(7.0, 2.3)).r, fino = texture(ruido, sitio.xy * vec2(46.0, 3.0) + 0.3).r;
	float borde = aparece * 1.25 - h - (n - 0.5) * 0.22;
	if (borde < 0.0) discard;
	vec3 luz = mix(luz_a, luz_b, m.a);
	vec3 acero = mix(vec3(0.055, 0.052, 0.062), vec3(0.16, 0.155, 0.17), n * 0.6 + fino * 0.5);
	vec3 oro = mix(vec3(0.42, 0.22, 0.055), vec3(0.86, 0.55, 0.20), fino * 0.55 + n * 0.45);
	vec3 filo = mix(vec3(0.95, 0.72, 0.38), vec3(0.72, 0.62, 0.95), m.a);
	ALBEDO = mix(mix(acero, oro, m.g), filo, m.r * 0.85);
	METALLIC = 0.92; SPECULAR = 0.6;
	ROUGHNESS = clamp(mix(0.34 + 0.22 * (fino - 0.5), 0.26, max(m.r, m.g * 0.6)), 0.12, 1.0);
	// reflejo de estudio propio: en el móvil no hay reflejos de verdad y el metal se quedaría negro
	vec3 r = reflect(-VIEW, normalize(NORMAL));
	vec3 rw = (INV_VIEW_MATRIX * vec4(r, 0.0)).xyz;
	float banda = smoothstep(0.10, 0.55, rw.y) * (1.0 - smoothstep(0.70, 0.98, rw.y)) + 0.55 * smoothstep(0.55, 0.95, abs(rw.x)) * smoothstep(-0.3, 0.2, rw.y);
	float fr = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	vec3 refl = ALBEDO * (mix(0.20, 0.55, m.g) + 1.25 * banda + 0.45 * max(dot(normalize(NORMAL), normalize(vec3(-0.4, 0.7, 0.6))), 0.0)) + vec3(0.30, 0.34, 0.42) * fr * 0.55;
	float pulso = 0.75 + 0.25 * sin(TIME * 3.0 - h * 14.0);
	vec3 e = refl * 0.75;
	e += luz * m.b * (1.1 + 2.4 * carga) * pulso;
	e += luz * m.r * (0.10 + 1.5 * carga);
	e += mix(luz, vec3(1.0), 0.5) * smoothstep(0.10, 0.0, borde) * 3.0 * step(aparece, 0.995);
	EMISSION = e;
}
