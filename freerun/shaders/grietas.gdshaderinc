// Grietas y juntas gastadas de las paredes: siempre están ahí y son justo donde el atleta mete los dedos al escalar.
// El mismo cálculo, con los mismos números, está en scripts/player/trepar.gd (sitio): si se cambia uno, se cambia el otro.
const vec2 GRIETA_CEL = vec2(0.27, 0.29);
uint grieta_hash(ivec3 c) {
	uint h = (uint(c.x) * 73856093u) ^ (uint(c.y) * 19349663u) ^ (uint(c.z) * 83492791u);
	h ^= h >> 13u;
	h *= 1274126177u;
	return h ^ (h >> 16u);
}
// x: hueco oscuro · y: canto de abajo, que coge luz
vec2 grietas(vec3 p, vec3 n, float lejos) {
	if (abs(n.y) > 0.45 || lejos > 12.0) { return vec2(0.0); }
	bool ez = abs(n.x) > abs(n.z);
	float u = ez ? p.z : p.x;
	int cx = int(floor(u / GRIETA_CEL.x + 0.5));
	vec2 r = vec2(0.0);
	for (int k = -1; k <= 1; k++) {
		int i = cx + k;
		// cada columna va a una altura distinta: así no se ven filas
		float sube = float((i * 7 % 11 + 11) % 11) / 11.0 - 0.5;
		int j = int(floor(p.y / GRIETA_CEL.y - sube + 0.5));
		uint h = grieta_hash(ivec3(i, j, ez ? 1 : 0));
		if ((h / 1000000u) % 100u >= 70u) { continue; }
		float u0 = (float(i) + (float(h % 100u) / 100.0 - 0.5) * 0.5) * GRIETA_CEL.x;
		float y0 = (float(j) + sube + (float((h / 100u) % 100u) / 100.0 - 0.5) * 0.4) * GRIETA_CEL.y;
		float a1 = float((h / 10000u) % 100u) / 100.0;
		float a2 = float((h / 7u) % 101u) / 101.0;
		float x = u - u0;
		float cola = mix(0.10, 0.27, a2);                 // la raja sigue, muy fina, a los lados
		if (abs(x) >= cola) { continue; }
		float s = x / mix(0.035, 0.105, a1 * a1);         // la boca: donde caben los dedos
		float t = x / cola;
		float f = float(h % 31u);
		float eje = x * (a2 - 0.5) * 0.24 + t * t * 0.05 * (a1 - 0.5) + 0.0045 * (sin(u * 37.0 + f) - sin(u0 * 37.0 + f))
				+ 0.0024 * sin(u * 97.0 + f * 2.0) + 0.0012 * sin(u * 263.0);
		float d = p.y - y0 - eje;
		float boca = max(1.0 - s * s, 0.0);
		float g = 0.0085 * boca * (0.7 + 0.3 * sin(u * 157.0 + f)) + 0.0011 * (1.0 - t * t);
		float px = max(fwidth(p.y), 0.0008);
		float hondo = mix(0.5, 1.0, boca) * mix(0.7, 1.0, a2);
		// más fina que un píxel: se aclara en vez de parpadear
		r.x = max(r.x, (1.0 - smoothstep(g - px, g + px, abs(d))) * hondo * min(1.0, 2.0 * g / px + 0.15));
		r.y = max(r.y, (1.0 - smoothstep(0.004, 0.014, abs(d + g + 0.007))) * boca);
	}
	return r * (1.0 - smoothstep(5.0, 12.0, lejos));
}
