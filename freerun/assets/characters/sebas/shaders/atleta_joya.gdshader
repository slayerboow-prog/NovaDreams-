shader_type spatial;
// Cadenas de oro: la malla va tendida a lo largo de una cuerda (x = avance, y = hacia fuera, z = ancho) y aquí se
// curva sobre los nudos que mueve la física (Joyas). El metal refleja un estudio dibujado (cielo, suelo cálido y dos
// ventanas) multiplicado por la luz que le llega de verdad: a la sombra se apaga.
render_mode cull_disabled;
uniform int nudos = 30;
uniform vec3 pos[32];
uniform vec3 fuera[32];
uniform float trenza = 0.0;       // 1 = collar plano (tejido fino en espiga)
uniform vec3 oro : source_color = vec3(1.0, 0.77, 0.34);
varying vec3 eje;
vec3 cr(vec3 a, vec3 b, vec3 c, vec3 d, float t) { return 0.5 * ((2.0 * b) + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t); }
vec3 dcr(vec3 a, vec3 b, vec3 c, vec3 d, float t) { return 0.5 * ((c - a) + 2.0 * (2.0 * a - 5.0 * b + 4.0 * c - d) * t + 3.0 * (3.0 * b - a - 3.0 * c + d) * t * t); }
void vertex() {
	float u = mod(UV2.x, float(nudos));
	int i = int(floor(u)); float t = u - float(i);
	int a = (i + nudos - 1) % nudos; int c = (i + 1) % nudos; int d = (i + 2) % nudos;
	vec3 p = cr(pos[a], pos[i], pos[c], pos[d], t);
	vec3 T = normalize(dcr(pos[a], pos[i], pos[c], pos[d], t));
	vec3 n = mix(fuera[i], fuera[c], t);
	vec3 N = normalize(n - T * dot(T, n));
	vec3 B = cross(T, N);
	VERTEX = p + T * VERTEX.x + N * VERTEX.y + B * VERTEX.z;
	NORMAL = normalize(T * NORMAL.x + N * NORMAL.y + B * NORMAL.z);
	eje = (MODELVIEW_MATRIX * vec4(T, 0.0)).xyz;
}
varying vec3 refl;
vec3 estudio(vec3 r) {
	float h = r.y;
	vec3 c = mix(vec3(0.30, 0.20, 0.10), vec3(0.16, 0.12, 0.08), smoothstep(-0.9, -0.05, h));
	c = mix(c, vec3(0.62, 0.66, 0.72), smoothstep(-0.03, 0.10, h));
	c = mix(c, vec3(0.95, 0.98, 1.05), smoothstep(0.35, 0.95, h));
	c += vec3(1.9) * smoothstep(0.86, 0.95, dot(r, normalize(vec3(0.55, 0.62, 0.45))));
	c += vec3(1.1) * smoothstep(0.90, 0.96, dot(r, normalize(vec3(-0.75, 0.25, 0.35))));
	return c;
}
void fragment() {
	vec3 N = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	if (trenza > 0.5) {
		// espiga: escamas finas a un lado y a otro del centro; de lejos se funden en brillo
		float px = fwidth(UV.x) / 1.15;
		float f = fract(UV.x / 1.15 + abs(UV.y) * 0.75) - 0.5;
		float ve = 1.0 - smoothstep(0.35, 0.9, px);
		N = normalize(N + normalize(eje) * f * 0.75 * ve + cross(N, normalize(eje)) * sign(UV.y) * 0.10 * ve);
	}
	vec3 V = normalize(VIEW);
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-V, N), 0.0)).xyz;
	float fr = pow(1.0 - clamp(dot(N, V), 0.0, 1.0), 5.0);
	refl = estudio(r) * mix(oro, vec3(1.0, 0.96, 0.88), fr * 0.7);
	NORMAL = N;
	ALBEDO = refl * 0.62;
	ROUGHNESS = 0.22; METALLIC = 0.0; SPECULAR = 0.0;
}
void light() {
	float l = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 H = normalize(LIGHT + VIEW);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.16 + 0.20 * l) ;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * oro * pow(clamp(dot(NORMAL, H), 0.0, 1.0), 90.0) * 1.1 * step(0.0, dot(NORMAL, LIGHT));
}
