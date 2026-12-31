shader_type spatial;
render_mode cull_disabled, fog_disabled;
// El meteorito: una roca irregular, negra, con grietas que arden y un boquete por el que se ve lo que lleva dentro.
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap;
uniform vec3 boquete = vec3(0.35, 0.22, 0.91);      // hacia dónde mira el boquete (en las medidas de la roca)
uniform float calor = 0.0;                           // 0: fría, en el espacio · 1: ardiendo al entrar
uniform vec3 frente = vec3(0.0, -0.6, 0.8);          // hacia dónde cae (en el mundo): esa cara es la que arde
varying vec3 lp;
varying vec3 wn;
varying float hondo;

float n3(vec3 p) {
	return (texture(ruido, p.xy * 0.5).r + texture(ruido, p.yz * 0.5 + 0.37).r + texture(ruido, p.zx * 0.5 + 0.71).r) / 3.0;
}

void vertex() {
	// una patata de roca: bultos y hondonadas suaves (nada de púas), algo achatada, con el boquete hundido
	vec3 dir = normalize(VERTEX);
	float r = 0.80 + 0.13 * sin(dir.x * 3.1 + 0.7) * cos(dir.y * 2.6 + 0.3) + 0.09 * sin(dir.z * 4.7 + dir.x * 2.1 + 1.3)
		+ 0.06 * cos(dir.y * 7.3 + dir.z * 5.1) + 0.03 * sin(dir.x * 13.0 + dir.y * 11.0 + dir.z * 9.0);
	r *= 1.0 - 0.15 * abs(dir.y);
	hondo = smoothstep(0.80, 0.93, dot(dir, normalize(boquete)));
	r = mix(r, 0.36, hondo);
	VERTEX = dir * r;
	lp = VERTEX;
	wn = normalize((MODEL_MATRIX * vec4(dir, 0.0)).xyz);
}

void fragment() {
	// caras planas, como piedra partida
	vec3 nf = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	// la piel, áspera: el grano de la piedra mueve la luz
	vec3 grano = vec3(n3(lp * 5.5 + 0.1), n3(lp * 5.5 + 2.3), n3(lp * 5.5 + 4.1)) - 0.5;
	nf = normalize(nf + grano * 1.1);
	NORMAL = FRONT_FACING ? nf : -nf;
	float g = n3(lp * 1.3);
	float f = n3(lp * 4.2);
	vec3 base = mix(vec3(0.09, 0.08, 0.085), vec3(0.34, 0.29, 0.25), g) * (0.55 + 0.9 * f);
	float grieta = smoothstep(0.03, 0.0, abs(n3(lp * 2.2 + 3.1) - 0.5)) * (1.0 - hondo);
	vec3 em = vec3(1.0, 0.40, 0.10) * grieta * (0.30 + 2.2 * calor);
	em += vec3(0.50, 0.26, 1.0) * hondo * hondo * 1.5;                       // el hueco, alumbrado por el cubo
	float cara = clamp(dot(wn, normalize(frente)), 0.0, 1.0);
	em += vec3(1.0, 0.52, 0.16) * pow(cara, 1.4) * calor * 2.6 * (0.55 + 0.9 * f);
	ALBEDO = base;
	ROUGHNESS = 0.94;
	SPECULAR = 0.25;
	EMISSION = em;
}
