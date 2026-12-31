shader_type spatial;
render_mode unshaded, cull_disabled;
// Subsuelo y toboganes: la luz va horneada en el color de cada vértice (x2). tipo: 0 ladrillo, 1 hormigón, 2 metal, 3 tubo, 4 aviso, 5 madera, 6 tapa, 7 luz, 8 tobogán
uniform sampler2D ta : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform int tipo = 0;
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec3 n = normalize(wn); vec2 uv = abs(n.y) > 0.7 ? wp.xz : vec2(wp.x + wp.z, wp.y); float r = texture(ruido, uv * 0.09).r; vec3 c;
	if (tipo == 0) { c = texture(ta, uv * 0.5).rgb * 2.6 * mix(0.55, 1.15, r); c = mix(c, vec3(0.05, 0.09, 0.06), smoothstep(0.62, 0.80, texture(ruido, uv * vec2(0.5, 0.06)).g) * 0.38); }
	else if (tipo == 1) { c = texture(ta, uv * 0.33).rgb * 3.6 * mix(0.6, 1.1, r); }
	else if (tipo == 2) { c = vec3(0.20, 0.23, 0.24) * mix(0.6, 1.2, r); }
	else if (tipo == 3) { c = vec3(0.26, 0.34, 0.30) * mix(0.7, 1.15, r); }
	else if (tipo == 4) { float s = step(0.5, fract((uv.x + uv.y) * 1.6)); c = mix(vec3(0.03), vec3(0.95, 0.72, 0.05), s); }
	else if (tipo == 5) { c = vec3(0.30, 0.19, 0.10) * mix(0.6, 1.2, texture(ruido, uv * vec2(0.08, 1.2)).r); }
	else if (tipo == 6) { vec2 g = abs(fract(wp.xz * 5.0) - 0.5); c = vec3(0.10, 0.10, 0.11) * (0.6 + 0.8 * step(0.3, max(g.x, g.y))); }
	else if (tipo == 7) { c = vec3(4.0); }
	else { c = vec3(1.0) * mix(0.92, 1.05, r); }
	float l = tipo >= 8 || tipo == 4 ? 0.62 + 0.38 * clamp(dot(n, normalize(vec3(0.6, 0.5, -0.6))), 0.0, 1.0) + 0.25 * max(n.y, 0.0) : 1.0;
	ALBEDO = c * COLOR.rgb * 2.0 * l;
}
