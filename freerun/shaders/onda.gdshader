shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Onda de choque: borde de fuera cortado y blanco, cola que se deshace hacia dentro. `u` 0..1.
uniform float u = 0.0;
uniform float semilla = 0.0;
uniform vec3 tinte : source_color = vec3(0.2, 0.55, 1.0);
float az(float n) { return fract(sin(n * 91.7 + semilla) * 43758.5453); }
float ru(float x) { float i = floor(x), f = fract(x); return mix(az(i), az(i + 1.0), f * f * (3.0 - 2.0 * f)); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p), a = atan(p.y, p.x) / 6.28318 + 0.5;
	float e = 1.0 - pow(1.0 - u, 3.0);
	float n = ru(mod(a * 26.0, 26.0)) * 0.6 + ru(mod(a * 71.0, 71.0)) * 0.4;
	float fuera = mix(0.10, 0.94, e);
	float tr = smoothstep(0.34, 0.60, ru(mod(a * 9.0, 9.0)) + 0.25 * (n - 0.5) - 0.25 * u + 0.12);      // pinceladas sueltas, no un aro entero
	float cola = mix(0.42, 0.16, e) * (0.25 + 1.2 * n);
	float x = (fuera - r) / cola;
	float an = step(0.0, x) * pow(clamp(1.0 - x, 0.0, 1.0), 1.6);
	float gr = mix(0.05, 0.012, e) * (0.4 + n);
	float filo = smoothstep(0.0, 0.006, fuera - r) * smoothstep(gr, 0.0, fuera - r);
	float v = pow(1.0 - u, 1.4);
	float jir = smoothstep(0.30, 0.55, n + an * 0.35);
	ALBEDO = (mix(tinte, vec3(0.75), 0.45) * an * jir * 0.55 + vec3(0.55) * filo) * tr;
	ALPHA = v;
}
