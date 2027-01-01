shader_type spatial;
// Lo que sale de la cabeza en el modo dominado: columna de luz (ancestral) o lengua de fuego violeta (oscura). Mira siempre a cámara, de pie.
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fuerza = 0.0;
uniform float oscura = 0.0;
uniform vec3 pie = vec3(0.0);
uniform vec3 camara = vec3(0.0);
uniform vec3 deriva = vec3(0.0);
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
void vertex() {
	float h = 1.0 - UV.y;
	float alto = mix(7.0, 0.95, oscura);
	vec3 p = pie + vec3(0.0, h * alto, 0.0) - deriva * h * h * mix(0.25, 1.0, oscura);
	vec3 l = normalize(cross(vec3(0.0, 1.0, 0.0), camara - p) + vec3(1e-5));
	p += l * (UV.x - 0.5) * mix(0.62, 0.66, oscura);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	float h = 1.0 - UV.y, x = (UV.x - 0.5) * 2.0;
	float n = texture(ruido, vec2(x * 0.22, h * 1.4 - TIME * 0.9)).r;
	float n2 = texture(ruido, vec2(x * 0.5 + 0.4, h * 0.55 - TIME * 1.1)).r;
	float d = abs(x + (n - 0.5) * 0.10);
	vec3 a = vec3(1.0, 0.64, 0.24) * exp(-d * d * 1900.0) * 1.9 + vec3(0.85, 0.34, 0.04) * (exp(-d * d * 90.0) * 0.34 + exp(-d * d * 9.0) * 0.13 * (0.5 + n));
	a *= smoothstep(0.0, 0.02, h) * pow(1.0 - h, 0.8) * (0.8 + 0.5 * n);
	float xo = x + (n2 - 0.5) * 1.5 * h + 0.12 * sin(h * 7.0 - TIME * 5.0) * h;
	float an = mix(0.34, 0.02, pow(h, 0.7));
	float ll = smoothstep(an, 0.0, abs(xo)) * smoothstep(1.0, 0.55, h) * smoothstep(0.0, 0.08, h);
	float hebra = exp(-pow(abs(xo + 0.10 * sin(h * 15.0 - TIME * 7.0)) * 16.0, 2.0)) * smoothstep(0.95, 0.5, h) * smoothstep(0.0, 0.08, h);
	vec3 o = vec3(0.42, 0.06, 1.0) * ll * (0.5 + 1.1 * n2) + vec3(0.92, 0.66, 1.0) * hebra * 1.5;
	ALBEDO = mix(a, o, oscura) * fuerza;
	ALPHA = 1.0;
}
