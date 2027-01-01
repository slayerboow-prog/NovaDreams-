shader_type spatial;
render_mode cull_disabled, fog_disabled;
// Paño viejo que mueve el viento, con las alas pintadas y el bajo deshilachado
uniform sampler2D signo : filter_linear_mipmap;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 pano : source_color = vec3(0.46, 0.05, 0.05);
void vertex() {
	float y = UV.y; float t = TIME;
	float o = sin(y * 5.0 - t * 1.9 + UV.x * 1.6) * 0.10 + sin(y * 9.0 - t * 3.1 - UV.x * 2.2) * 0.035;
	VERTEX.z += o * y + 0.06 * y * y * sin(t * 0.6);
	NORMAL = normalize(vec3(0.0, (cos(y * 5.0 - t * 1.9 + UV.x * 1.6) * 0.5 + cos(y * 9.0 - t * 3.1 - UV.x * 2.2) * 0.3) * y * 0.55, 1.0));
}
void fragment() {
	float h = texture(ruido, UV * vec2(3.0, 0.7)).r; float s = texture(ruido, UV * vec2(0.5, 0.9) + 0.3).g; float hi = texture(ruido, UV * vec2(9.0, 22.0)).b;
	if (UV.y > 0.90 + 0.10 * h || abs(UV.x - 0.5) > 0.487 + 0.02 * hi) { discard; }
	vec2 q = (UV - vec2(0.5, 0.46)) * vec2(1.0, 2.05) / 0.78 + 0.5;
	float l = (q.x > 0.0 && q.x < 1.0 && q.y > 0.0 && q.y < 1.0) ? texture(signo, q).r : 0.0;
	vec3 c = mix(pano, vec3(0.62, 0.58, 0.52), l * smoothstep(0.24, 0.46, s + hi * 0.2));
	c = mix(c, vec3(0.50, 0.45, 0.40), smoothstep(0.80, 0.98, UV.y) * 0.75);
	ALBEDO = c * (0.45 + 0.55 * s) * (0.72 + 0.46 * hi);
	ROUGHNESS = 0.95; SPECULAR = 0.1;
	BACKLIGHT = c * 0.20;
}
