shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// Paisaje real de alrededor: color de la foto aérea, sol y aire según la distancia
uniform vec3 aire : source_color = vec3(0.74, 0.76, 0.80); uniform vec3 sol = vec3(0.652, 0.44, -0.758); uniform float luz = 1.0; uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	float d = distance(wp, CAMERA_POSITION_WORLD); vec3 n = normalize(wn); vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)); float nu = texture(ruido, wp.xz * 0.06).r * 0.6 + texture(ruido, wp.xz * 0.31 + wp.y * 0.2).g * 0.4; c *= 0.82 + 0.36 * nu;
	if (abs(n.y) < 0.3) { vec2 v = vec2(dot(wp, normalize(cross(vec3(0.0, 1.0, 0.0), n))), wp.y); vec2 f = abs(fract(v / vec2(3.1, 3.2)) - 0.5); float fw = clamp(fwidth(v.x) + fwidth(v.y), 0.0, 1.0); float w = (1.0 - smoothstep(0.20, 0.23, f.x)) * (1.0 - smoothstep(0.24, 0.27, f.y)) * (1.0 - smoothstep(0.6, 2.2, fw * 1.6)); c *= 1.0 - 0.62 * max(w, 0.22 * smoothstep(0.6, 2.2, fw * 1.6)); }      // ventanas de los edificios de fuera
	vec3 l = vec3(0.86, 0.94, 1.06) * (0.62 + 0.38 * n.y) + vec3(1.55, 1.38, 1.12) * max(dot(n, normalize(sol)), 0.0); ALBEDO = mix(c * l * (n.y > 0.5 ? 0.82 : 1.2), aire * 0.85, 0.05 + 0.95 * (1.0 - exp(-d * 0.00072))) * luz;
}
