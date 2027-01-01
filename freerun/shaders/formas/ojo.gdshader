shader_type spatial;
// Un ojo de las fusiones, como en la lámina: una almendra pequeña al blanco vivo, el resplandor que llena la cuenca
// y un hilo de energía fino y ondulado que se escapa hacia la sien. Está puesto en la cara en 3D (no mira a cámara): respeta la perspectiva.
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fuerza = 0.0;
uniform float oscura = 0.0;
uniform vec3 fuera = vec3(1.0, 0.0, 0.0);  // hacia la sien
uniform vec3 arriba = vec3(0.0, 1.0, 0.0);
uniform vec3 frente = vec3(0.0, 0.0, 1.0);
uniform float acerca = 0.05;               // m hacia la cámara: por delante de la nebulosa
uniform float azar = 0.0;
uniform float escala = 1.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec2 m;                            // metros: x hacia la sien, y hacia arriba
void vertex() {
	m = vec2(mix(-0.055, 0.235, UV.x), mix(0.060, -0.060, UV.y));
	float x = max(m.x - 0.018, 0.0);
	vec3 p = MODEL_MATRIX[3].xyz + (fuera * m.x * (1.0 - 1.2 * x) + arriba * m.y - frente * x * x * 4.2) * escala;      // se ciñe a la sien
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	v.xyz *= 1.0 - acerca / max(length(v.xyz), 0.6);
	POSITION = PROJECTION_MATRIX * v;
}
uniform float fiera = 0.0;                // 0 el ojo aprobado, el del ancestral · 1 rasgado (descartado: no se usa)
uniform float relleno = 0.0;              // 1 = no hay cara debajo (nebulosa): el globo encendido también lo dibuja este sombreado
void fragment() {
	float px = max(length(vec2(dFdx(m.x), dFdy(m.x))) + length(vec2(dFdx(m.y), dFdy(m.y))), 1e-5) * 0.5;      // m por píxel: de lejos no se deshace
	vec3 c1 = mix(vec3(1.0, 0.42, 0.045), vec3(0.34, 0.03, 1.0), oscura), c2 = mix(vec3(1.0, 0.72, 0.30), vec3(0.72, 0.28, 1.0), oscura), c3 = mix(vec3(1.0, 0.95, 0.80), vec3(1.0, 0.86, 1.0), oscura);
	float tt = 0.92 + 0.08 * sin(TIME * 9.0 + azar * 20.0);
	// ---- forma: x de -1 (lagrimal, bajo) a 1 (rabillo, alto). La ceja corta por arriba casi recta: mirada fiera
	float L = max(mix(0.0155, 0.0270, fiera), px * 3.0);
	float x = (m.x - mix(0.0, 0.010, fiera)) / L, xc = clamp(x, -1.0, 1.0);
	float medio = mix(0.16, 0.30, fiera) * x + mix(0.02, 0.13, fiera) * x * x - mix(0.0, 0.06, fiera);
	float y = m.y / L - medio;
	float ab = 1.0 - xc * xc;
	float su = mix(0.38, 0.17, fiera) * ab * (1.0 + 0.35 * xc * fiera), ba = mix(0.34, 0.40, fiera) * pow(ab, 0.85) * (1.0 + 0.25 * xc * fiera);
	float p = px / L;
	float k = y > 0.0 ? 1.0 - y / max(su, p) : 1.0 + y / max(ba, p);      // 1 en el eje, 0 en el párpado
	float dentro = smoothstep(0.0, clamp(1.6 * p / 0.2, 0.06, 0.6), k) * smoothstep(1.0, 0.94, abs(x));
	// dentro: brasa violeta que llega al blanco solo en el eje, con vetas que corren hacia el rabillo
	float n = textureLod(ruido, vec2(x * 0.11 - TIME * 0.30 + azar, y * 0.42 + azar), 0.0).r;
	float eje = pow(clamp(k, 0.0, 1.0), 2.4) * smoothstep(1.0, 0.25, abs(x - 0.06));
	vec3 iris = mix(c1 * 0.75, c2 * 1.05, smoothstep(0.10, 0.75, k + (n - 0.5) * 1.1)) + c3 * smoothstep(0.42, 1.0, eje + (n - 0.5) * 0.34) * 2.3;
	float parpado = exp(-pow(k / 0.10, 2.0)) * smoothstep(1.06, 0.90, abs(x));
	vec3 col = iris * dentro + c2 * parpado * 0.9;
	// el globo encendido: la almendra entera llena de color, como se ve la del personaje en la ancestral
	float gx = m.x / 0.0168, ga = max(1.0 - gx * gx, 0.0), gy = (m.y - 0.0016 * gx) / (m.y > 0.0 ? 0.0108 : 0.0112);
	float globo = smoothstep(0.0, 0.16, ga - gy * gy / max(pow(ga, 0.15), 0.1)) * step(abs(gx), 1.0);
	col += mix(vec3(1.5, 0.75, 0.16), vec3(0.50, 0.07, 1.45), oscura) * globo * relleno * (0.85 + 0.25 * (1.0 - gy * gy));
	// resplandor que se pega a la cuenca
	vec2 g = vec2(x * 0.62, (m.y / L - medio * 0.9) * 1.55);
	float gl = exp(-dot(g, g) * 1.25);
	col += c1 * gl * mix(0.95, 0.75, fiera) * (1.0 - 0.6 * dentro);
	// ---- fuego que se escapa por el rabillo y se alarga hacia atrás
	float fx = max(m.x - mix(L * 0.45, 0.010 + L * 0.42, fiera), 0.0), largo = mix(0.060, 0.190, fiera), u = clamp(fx / largo, 0.0, 1.0);
	float o1 = textureLod(ruido, vec2(fx * 1.7 - TIME * 0.55 + azar, azar * 3.0 + TIME * 0.06), 1.0).r - 0.5;
	float cy = L * mix(0.18, 0.115, fiera) + fx * mix(0.10, 0.44 - 0.16 * u, fiera) + o1 * 0.050 * u;
	float an = mix(0.0026, 0.0115, fiera) * (1.0 - u) * smoothstep(-0.02, 0.22, u) + px * 0.5;
	float q = (m.y - cy) / an;
	float fl = textureLod(ruido, vec2(fx * 3.6 - TIME * 1.15 + azar, m.y * 9.0 + azar * 2.0), 0.0).r * 0.6 + textureLod(ruido, vec2(fx * 8.5 - TIME * 1.9, m.y * 20.0), 0.0).r * 0.4;
	float lengua = smoothstep(0.02, 0.34, (1.0 - abs(q)) * 0.62 + (fl - 0.5) * 2.3 - u * 0.45) * smoothstep(0.0, 0.16, u) * smoothstep(1.0, 0.55, u);
	float alma = smoothstep(0.34, 0.80, (1.0 - abs(q)) * 0.75 + (fl - 0.5) * 1.5 - u * 0.55) * smoothstep(0.04, 0.20, u);
	col += (c1 * lengua * 1.25 + c2 * lengua * lengua * 0.9 + c3 * alma * 1.1) * mix(0.55, 1.0, fiera);
	col += c1 * exp(-q * q * 0.16) * smoothstep(0.0, 0.05, u) * (1.0 - u) * (1.0 - u) * 0.34;
	// dos hilos finos que acompañan al fuego
	for (int i = 0; i < 2; i++) {
		float fi = float(i), o2 = textureLod(ruido, vec2(fx * 2.3 - TIME * 0.35 + fi * 0.41 + azar, fi * 0.33 + TIME * 0.05), 0.0).r - 0.5;
		float d = m.y - (cy + (fi - 0.5) * 0.030 * u + o2 * 0.085 * u), gr = max(mix(0.0013, 0.0004, u), px * 0.75);
		col += (c2 * exp(-d * d / (gr * gr)) * 1.1 + c1 * exp(-d * d / (gr * gr * 26.0)) * 0.30) * smoothstep(0.0, 0.06, u) * pow(1.0 - u, 0.8);
	}
	ALBEDO = col * fuerza * tt * smoothstep(0.060, 0.045, abs(m.y));
	ALPHA = 1.0;
}
