shader_type spatial;
// Lo que brilla: 0 cristal de ventana (unas encendidas, otras no), 1 rótulo de neón con caracteres, 2 tubo, 3 torre lejana
uniform vec3 color = vec3(0.2, 0.8, 1.0);
uniform vec3 color2 = vec3(1.0, 0.25, 0.1);
uniform int tipo = 0;
uniform float fuerza = 1.6;
varying vec3 wp;
varying vec3 wn;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec2 q = abs(wn.x) > abs(wn.z) ? vec2(wp.z, wp.y) : vec2(wp.x, wp.y);
	vec3 e = vec3(0.0);
	vec3 c = vec3(0.012, 0.018, 0.026);
	float r = 0.12;
	if (tipo == 0) {
		float s = COLOR.r;                       // suerte de cada ventana
		vec3 t = s > 0.86 ? vec3(0.35, 0.85, 1.0) : vec3(1.0, 0.56, 0.22);
		float vis = smoothstep(0.0, 1.0, COLOR.g);
		// lo que se intuye dentro: baldas con género, una lámpara que cae y el fondo en penumbra (se mueve con la mirada)
		vec3 vw = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		vec2 par = (abs(wn.x) > abs(wn.z) ? vec2(vw.z, vw.y) : vec2(vw.x, vw.y)) / max(abs(dot(vw, wn)), 0.25);
		vec2 i = q - par * 0.55 + s * 7.0;
		float balda = smoothstep(0.90, 0.94, fract(i.y * 2.3));
		vec2 g = vec2(floor(i.x * 7.0), floor(i.y * 2.3));
		float alto = 0.25 + 0.55 * h(g);
		float bulto = step(fract(i.y * 2.3), alto) * step(0.10, fract(i.x * 7.0));
		float lamp = exp(-3.0 * length(vec2(fract(i.x * 0.55) - 0.5, (fract(i.y * 0.32) - 0.65) * 1.4)));
		vec3 gen = mix(vec3(0.35, 0.18, 0.12), vec3(0.75, 0.65, 0.5), h(g + 3.0));
		vec3 fondo = t * (0.16 + 0.85 * lamp) * mix(vec3(0.9), gen, bulto * 0.8) * (1.0 - 0.7 * balda);
		e = s > 0.62 ? fondo * fuerza * mix(0.55, 1.0, vis) : vec3(0.004, 0.007, 0.010);
	} else if (tipo == 1) {
		vec2 g = q * 17.0;
		vec2 id = floor(g / vec2(4.0, 5.0));
		vec2 l = mod(floor(g), vec2(4.0, 5.0));
		float on = step(0.45, h(id * 7.0 + l)) * step(0.5, l.x) * step(0.5, l.y);
		float par = h(id + floor(TIME * 0.7)) > 0.03 ? 1.0 : 0.25;
		c = color * 0.10;
		e = mix(color * 0.32, mix(color, vec3(1.0), 0.55) * fuerza * 1.5, on) * par;
	} else if (tipo == 2) {
		e = color * fuerza;
		c = color * 0.3;
	} else if (tipo == 4) {
		vec2 g = q * 0.9;
		vec2 id = floor(g / vec2(4.0, 5.0));
		vec2 l = mod(floor(g), vec2(4.0, 5.0));
		float on = step(0.45, h(id * 7.0 + l)) * step(0.5, l.x) * step(0.5, l.y);
		c = color * 0.05;
		e = mix(color * 0.22, color * fuerza, on);
	} else {
		vec2 g = q * vec2(0.30, 0.42);
		vec2 id = floor(g); vec2 f = fract(g);
		float on = step(0.86, h(id)) * step(0.18, f.x) * step(f.x, 0.82) * step(0.3, f.y) * step(f.y, 0.75);
		float franja = step(0.93, h(vec2(id.x * 0.25, 3.0))) ;
		c = vec3(0.030, 0.036, 0.044) * (0.7 + 0.6 * h(vec2(floor(q.y * 0.08), 1.0)));
		e = on * mix(vec3(0.35, 0.8, 1.0), vec3(1.0, 0.55, 0.22), step(0.6, h(id + 5.0))) * fuerza;
		e += franja * color * 0.9;
		r = 0.5;
	}
	ALBEDO = c; EMISSION = e; ROUGHNESS = r; SPECULAR = 0.5;
}
