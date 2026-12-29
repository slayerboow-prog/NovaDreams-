shader_type spatial;
// PRECURSOR: aros de bronce que giran en sentidos contrarios alrededor de un cristal encendido.
// UV.x: pieza (0 = aro de fuera, 0.5 = aro de dentro, 1 = cristal). UV.y: ancho de la cara. UV2: casilla de la runa y si lleva.
render_mode cull_back;
varying float pieza;
varying float fase;
varying vec3 local;

mat3 giro(vec3 e, float a) {
	float c = cos(a), s = sin(a), t = 1.0 - c;
	return mat3(vec3(t*e.x*e.x + c, t*e.x*e.y + s*e.z, t*e.x*e.z - s*e.y),
		vec3(t*e.x*e.y - s*e.z, t*e.y*e.y + c, t*e.y*e.z + s*e.x),
		vec3(t*e.x*e.z + s*e.y, t*e.y*e.z - s*e.x, t*e.z*e.z + c));
}

void vertex() {
	pieza = UV.x;

	fase = MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z * 0.9;
	float t = TIME + fase;
	mat3 m = pieza < 0.25 ? giro(vec3(0.0, 1.0, 0.0), t * 1.1) : (pieza < 0.75 ? giro(normalize(vec3(0.35, 1.0, 0.0)), -t * 1.7) : giro(vec3(0.0, 1.0, 0.0), t * 0.6));
	local = m * VERTEX;
	VERTEX = local + vec3(0.0, sin(t * 1.8) * 0.05, 0.0);
	NORMAL = m * NORMAL;
}

float azar(vec2 c) { return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453); }

float raya(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

// Escritura de los Ancestrales: órbitas, arcos y puntos unidos por una línea. Devuelve lo lejos que queda el trazo.
float runa(vec2 q) {
	float c = floor(q.x);
	vec2 f = vec2(fract(q.x) - 0.5, q.y - 0.5);
	float h = azar(vec2(c, 1.0)), k = azar(vec2(c, 2.0)), j = azar(vec2(c, 3.0));
	float r = 0.17 + 0.07 * k;
	vec2 o = vec2(0.0, (h - 0.5) * 0.24);
	float aro = abs(length(f - o) - r);
	if (h > 0.45) { aro = max(aro, (f.y - o.y) * (k > 0.5 ? 1.0 : -1.0) - 0.02); }     // media órbita
	float d = aro;
	d = min(d, length(f - o) - (j > 0.5 ? 0.05 : -1.0));                              // el punto del centro
	float s = k > 0.5 ? 1.0 : -1.0;
	d = min(d, raya(f, o + vec2(0.0, r * s), vec2((j - 0.5) * 0.5, 0.4 * s)));
	if (j < 0.6) { d = min(d, raya(f, vec2(-0.28, -0.34 * s), vec2(0.28, -0.34 * s))); }
	else { d = min(d, length(f - vec2(0.24, -0.3 * s)) - 0.045); }
	return d;
}

void fragment() {
	float ve = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float borde = pow(1.0 - ve, 3.0);
	float late = 0.85 + 0.15 * sin(TIME * 2.4 + fase);
	if (pieza > 0.75) {
		// cristal tallado: por dentro se adivinan las caras de atrás, cada una con su brillo
		vec3 ojo = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		vec3 nm = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		vec3 den = refract(-ojo, nm, 0.62);
		float luz = 0.0;
		for (int i = 1; i < 4; i++) {
			vec3 d = local + den * 0.055 * float(i);
			vec2 c = vec2(floor(atan(d.x, d.z) * 0.955 + 0.5 * float(i)), floor(d.y * 11.0 + d.x * 6.0 * (float(i) - 2.0)));
			luz += azar(c + float(i) * 7.0) / float(i + 1);
		}
		luz = pow(luz / 1.05, 2.2);
		ALBEDO = vec3(0.01, 0.05, 0.16);
		ROUGHNESS = 0.05;
		SPECULAR = 1.0;
		EMISSION = (mix(vec3(0.0, 0.07, 0.42), vec3(0.22, 0.78, 1.0), luz) * (0.55 + 1.1 * luz) + vec3(0.55, 0.9, 1.0) * borde * 0.9) * late;
	} else {
		float d = UV2.y > 0.5 ? runa(vec2(UV2.x, UV.y)) : 1.0;
		float g = 1.0 - smoothstep(0.03, 0.03 + max(fwidth(UV.y) * 1.2, 0.012), d);
		float surco = (1.0 - smoothstep(0.03, 0.085, d)) * (1.0 - g);                 // la sombra del grabado
		float canto = UV2.y > 0.5 ? smoothstep(0.42, 0.47, abs(UV.y - 0.5)) : 0.0;
		// reflejo de cielo y tierra pintado en la normal: el metal luce igual en el móvil, sin sondas
		float cielo = smoothstep(-0.2, 0.9, NORMAL.y + 0.25 * NORMAL.x);
		vec3 oro = mix(vec3(0.17, 0.075, 0.02), vec3(1.0, 0.66, 0.24), cielo) + vec3(1.0, 0.85, 0.55) * pow(max(1.0 - abs(NORMAL.y - 0.42) * 2.6, 0.0), 5.0) * 0.6;
		ALBEDO = mix(vec3(0.62, 0.38, 0.12), vec3(0.03, 0.06, 0.12), g) * (1.0 - 0.75 * surco);
		METALLIC = 0.35 * (1.0 - g);
		ROUGHNESS = 0.3;
		EMISSION = mix(oro * (0.3 + 0.2 * canto) * (1.0 - 0.8 * surco) + vec3(1.0, 0.7, 0.3) * borde * 0.35, vec3(0.2, 0.72, 1.0) * 1.35 * late, g);
	}
}
