shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Suelo reventado: placas que se separan (Voronoi) y fisuras largas en zigzag que corren hacia fuera; la luz de dentro corre con
// ellas, casi blanca en la punta, y se enfría hasta quedar la grieta oscura.
uniform float hondo = 0.0;          // 0..1: hasta dónde han corrido
uniform float luz = 0.0;            // 0..1: calor de dentro
uniform float ver = 0.0;            // 0..1: se borra al final
uniform float semilla = 0.0;
uniform vec3 tinte : source_color = vec3(1.0, 0.72, 0.08);
uniform vec3 suelo : source_color = vec3(0.6, 0.595, 0.585);
varying vec2 lugar;
void vertex() {
	vec3 c = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	lugar = UV * 2.0 - 1.0;
	VERTEX -= normalize(VERTEX - c) * 0.10;         // un poco hacia la cámara, por su mismo rayo: no lo tapa una junta del suelo
}
float az(float n) { return fract(sin(n * 91.7 + semilla * 13.1) * 4375.85); }
vec2 az2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))) + semilla) * 43758.5453); }
float quiebro(float x, float f) { float i = floor(x); return mix(az(i + f * 17.0), az(i + 1.0 + f * 17.0), fract(x)) - 0.5; }      // recta a recta: zigzag
float placas(vec2 x) {
	vec2 n = floor(x), f = fract(x), mr = vec2(0.0);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j)), r = g + az2(n + g) - f;
		float d = dot(r, r);
		if (d < md) { md = d; mr = r; }
	}
	md = 8.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j)), r = g + az2(n + g) - f;
		if (dot(mr - r, mr - r) > 0.0001) md = min(md, dot(0.5 * (mr + r), normalize(r - mr)));
	}
	return md;
}
void fragment() {
	vec2 p = lugar;
	float r = length(p), a = atan(p.y, p.x) / 6.28318 + 0.5;
	float corre = 1.05 * hondo;                                         // hasta dónde ha llegado la rotura
	float fis = 0.0, calor = 0.0;
	for (int i = 0; i < 8; i++) {
		float f = float(i), an = (f + 0.8 * az(f)) / 8.0, largo = mix(0.55, 0.98, az(f + 20.0));
		float q = quiebro(r * 9.0, f) * 0.10 + quiebro(r * 23.0, f + 9.0) * 0.03;
		float d = abs(fract(a - an + q * smoothstep(0.0, 0.25, r) + 0.5) - 0.5) * 6.28318 * r;
		float w = 0.019 * (1.0 - r / largo) * smoothstep(0.02, 0.24, r) * step(r, min(largo, corre));
		fis = max(fis, smoothstep(w, w * 0.55, d) * step(0.0005, w));
		calor = max(calor, exp(-d * 34.0) * step(r, min(largo, corre)) * (1.0 - r / largo));
	}
	float pl = placas(p * 5.5);
	float zona = 1.0 - smoothstep(0.30, 0.56, r + 0.10 * (az2(floor(p * 5.5)).x - 0.5));
	float wp = 0.026 * zona * hondo;
	float junta = smoothstep(wp, wp * 0.5, pl) * step(0.003, wp);
	calor = max(calor, exp(-pl * 11.0) * zona * 0.8);
	float g = max(fis, junta);
	float frente = exp(-pow((r - corre) * 6.0, 2.0)) * step(hondo, 0.999);
	vec3 caliente = mix(tinte * 1.25, vec3(1.5), clamp(pow(luz, 5.0) * 0.8 + frente, 0.0, 1.0));
	float gn = az2(floor(p * 160.0)).x;
	vec3 c = mix(suelo * (0.05 + 0.06 * gn), caliente, clamp(luz * 1.1 + frente, 0.0, 1.0));
	float hollin = (0.30 + 0.35 * gn) * hondo * (1.0 - smoothstep(0.25, 0.78, r + 0.16 * (placas(p * 3.0) - 0.4)));      // tierra molida alrededor
	float al = max(g * 0.96, hollin);
	c = mix(suelo * (0.20 + 0.22 * gn), c, g);
	float br = pow(calor, 1.6) * luz * 0.70;
	c = mix(c, tinte * 1.3, br * (1.0 - g));
	ALBEDO = c;
	ALPHA = max(al, br) * ver * (1.0 - smoothstep(0.92, 1.0, r));
}
