shader_type canvas_item;
// Mapa del mundo: lo que la foto aérea deja vacío o casi negro (laderas de las colinas del borde,
// fuera del mundo) se pinta como monte: verde oscuro y roca con ruido suave.
uniform vec2 meters = vec2(400.0, 770.0);
// Borde de la foto: se funde con el mar de fondo (agua honda) en vez de cortar en recto
uniform vec3 deep_sea = vec3(0.031, 0.133, 0.247);
uniform float edge = 0.06;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += noise(p) * a; p *= 2.03; a *= 0.5; }
	return v;
}
// Estilo cartográfico: filtro Kuwahara (alisa el grano de las texturas y conserva los bordes de
// calles y edificios), color algo más vivo y agua repintada en tonos limpios por profundidad.
uniform float smooth_px = 2.0;
uniform vec3 shallow_sea = vec3(0.16, 0.55, 0.72);
uniform vec3 mid_sea = vec3(0.07, 0.32, 0.52);

vec3 kuwahara(sampler2D tex, vec2 uv, vec2 px) {
	vec3 best = texture(tex, uv).rgb;
	float best_v = 1e9;
	for (int q = 0; q < 4; q++) {
		vec2 sg = vec2(q % 2 == 0 ? -1.0 : 1.0, q < 2 ? -1.0 : 1.0);
		vec3 m = vec3(0.0); vec3 m2 = vec3(0.0);
		for (int i = 0; i <= 2; i++) {
			for (int j = 0; j <= 2; j++) {
				vec3 t = texture(tex, uv + sg * vec2(float(i), float(j)) * px * smooth_px * 0.5).rgb;
				m += t; m2 += t * t;
			}
		}
		m /= 9.0;
		vec3 v = m2 / 9.0 - m * m;
		float vs = v.r + v.g + v.b;
		if (vs < best_v) { best_v = vs; best = m; }
	}
	return best;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a >= 0.5) {
		c.rgb = kuwahara(TEXTURE, UV, TEXTURE_PIXEL_SIZE);
		float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		if (c.b > c.r + 0.12 && c.b > c.g - 0.02 && c.b > 0.25) {
			// Agua: tres tonos limpios (orilla, media, honda) según lo clara que se ve en la foto
			float k = clamp((l - 0.25) / 0.45, 0.0, 1.0);
			vec3 w = mix(deep_sea, mid_sea, smoothstep(0.1, 0.45, k));
			w = mix(w, shallow_sea, smoothstep(0.55, 0.9, k));
			c.rgb = w;
		} else {
			c.rgb = clamp(mix(vec3(l), c.rgb, 1.18), 0.0, 1.0);   // algo más de color
			c.rgb = pow(c.rgb, vec3(1.05));
		}
	}
	if (c.a < 0.5 || c.r + c.g + c.b < 0.2) {
		vec2 p = UV * meters / 9.0;
		float n = fbm(p);
		vec3 g = mix(vec3(0.22, 0.34, 0.18), vec3(0.55, 0.5, 0.42), clamp((n - 0.5) * 2.4 + 0.4, 0.0, 1.0));
		g *= 0.85 + 0.3 * noise(p * 6.0);
		c = vec4(g, 1.0);
	}
	vec2 d = min(UV, 1.0 - UV);
	float f = smoothstep(0.0, edge, d.x) * smoothstep(0.0, edge * 1.3, d.y);
	COLOR = vec4(mix(deep_sea, c.rgb, f), c.a);
}
