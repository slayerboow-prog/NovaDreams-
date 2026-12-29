// Escritura de los Ancestrales, compartida por los Precursores, los artefactos y las piedras escritas.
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

