shader_type spatial;
// Peatones (MultiMesh): una llamada de dibujo para toda la multitud. Andar (cadera, rodilla,
// hombro y codo), bote y ropa de cada persona salen de INSTANCE_CUSTOM:
//   x = desfase del paso · y = pasos por segundo (0 = parado) · z = tono de la camiseta · w = semilla
// UV.x = parte del cuerpo (id / 10) · UV.y = lado (0 izquierda, 1 derecha). Ver crowd.gd.
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

varying vec3 col;
varying float rough;

vec3 hsv(float h, float s, float v) {
	vec3 k = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	return v * mix(vec3(1.0), k, s);
}

// giro alrededor del eje X que pasa por la altura `pivot` (a > 0: lo de abajo va hacia delante)
vec3 swing(vec3 v, float pivot, float a) {
	float y = v.y - pivot;
	return vec3(v.x, pivot + y * cos(a) - v.z * sin(a), y * sin(a) + v.z * cos(a));
}
vec3 swing_n(vec3 n, float a) {
	return vec3(n.x, n.y * cos(a) - n.z * sin(a), n.y * sin(a) + n.z * cos(a));
}

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float id = floor(UV.x * 10.0);
	float side = UV.y * 2.0 - 1.0;
	float ph = TIME * c.y * 3.14159 + c.x * 6.28318;
	float walk = min(c.y, 1.0);
	float amp = min(c.y, 2.4) * 0.3;
	float s = sin(ph) * side;
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	if (id >= 6.0 && id <= 8.0) {
		// rodilla: se dobla cuando la pierna pasa hacia delante
		if (id >= 7.0) {
			float kb = -(0.08 + max(0.0, cos(ph) * side) * 0.9 * walk * min(c.y, 2.0));
			v = swing(v, 0.5, kb);
			n = swing_n(n, kb);
		}
		float a = s * amp;
		v = swing(v, 0.9, a);
		n = swing_n(n, a);
	} else if (id >= 3.0 && id <= 5.0) {
		if (id >= 4.0) {
			float eb = 0.18 + max(0.0, -s) * 0.4 * walk;
			v = swing(v, 1.16, eb);
			n = swing_n(n, eb);
		}
		float a = -s * amp * 0.85;
		v = swing(v, 1.43, a);
		n = swing_n(n, a);
	}
	// bote y balanceo de hombros
	v.y += abs(sin(ph)) * 0.03 * walk;
	VERTEX = v;
	NORMAL = n;
	float m = c.w;
	vec3 skin = mix(vec3(0.93, 0.74, 0.6), vec3(0.33, 0.21, 0.14), fract(m * 7.31));
	vec3 shirt = hsv(c.z, 0.35 + 0.4 * fract(m * 2.3), 0.62 + 0.3 * fract(m * 4.1));
	vec3 pants = mix(vec3(0.14, 0.18, 0.3), vec3(0.78, 0.72, 0.6), step(0.6, fract(m * 3.13)));
	pants = mix(pants, vec3(0.1, 0.1, 0.11), step(0.86, fract(m * 9.7)));
	vec3 hair = mix(vec3(0.06, 0.045, 0.035), vec3(0.55, 0.38, 0.2), step(0.72, fract(m * 5.77)));
	bool short_sleeve = fract(m * 11.3) > 0.4;
	bool shorts = fract(m * 13.7) > 0.55;
	vec3 shoe = mix(vec3(0.92), vec3(0.08), step(0.5, fract(m * 17.1)));
	if (id < 0.5) col = skin;
	else if (id < 1.5) col = hair;
	else if (id < 3.5) col = shirt;
	else if (id < 4.5) col = short_sleeve ? skin : shirt;
	else if (id < 5.5) col = skin;
	else if (id < 6.5) col = pants;
	else if (id < 7.5) col = shorts ? skin : pants;
	else if (id < 8.5) col = shoe;
	else if (id < 9.5) col = skin;
	else col = vec3(0.04);
	rough = (id < 0.5 || id == 5.0 || id == 9.0) ? 0.55 : 0.85;
}

void fragment() {
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
}
