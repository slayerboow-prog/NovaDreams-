shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;
// Copas del monte de alrededor: la dirección de cada vértice va en el color; borde deshilachado con el ruido
uniform vec3 aire : source_color = vec3(0.74, 0.76, 0.80); uniform vec3 sol = vec3(0.652, 0.44, -0.758); uniform float luz = 1.0; uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 wp; varying vec3 nr;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; nr = COLOR.rgb * 2.0 - 1.0; }
void fragment() {
	vec3 n = normalize(nr); vec3 v = CAMERA_POSITION_WORLD - wp; float d = length(v); v /= d; float r1 = texture(ruido, wp.xz * 0.19 + wp.y * vec2(0.13, 0.21)).r; float r2 = texture(ruido, wp.zx * 0.47 + wp.y * vec2(0.37, 0.29)).g; float h = r1 * 0.5 + r2 * 0.5;
	if (h > 0.30 + 1.5 * max(dot(n, v), 0.0)) { discard; }
	float gr = texture(ruido, floor(wp.xz / 9.0) * 0.137).r; vec3 c = mix(vec3(0.030, 0.062, 0.016), vec3(0.085, 0.120, 0.030), gr) * (0.45 + 1.25 * h);
	vec3 l = vec3(0.90, 1.0, 1.05) * (0.60 + 0.45 * n.y) + vec3(2.6, 2.3, 1.7) * pow(max(dot(n, normalize(sol)) * 0.6 + 0.4, 0.0), 2.0);
	ALBEDO = mix(c * l, aire * 0.85, 0.05 + 0.95 * (1.0 - exp(-d * 0.00072))) * luz;
}
