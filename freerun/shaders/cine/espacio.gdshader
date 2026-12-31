shader_type sky;
// El espacio: negro, con estrellas por todas partes que parpadean despacio y un brazo de la galaxia
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap;

float h(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void sky() {
	vec3 d = EYEDIR;
	vec3 c = vec3(0.0012, 0.0016, 0.005);
	for (int k = 0; k < 2; k++) {
		vec3 q = d * (k == 0 ? 230.0 : 120.0);
		vec3 i = floor(q);
		float s = h(i.xy + i.z * (k == 0 ? 17.0 : 29.0));
		float guino = 0.7 + 0.3 * sin(TIME * (1.2 + 3.5 * fract(s * 91.7)) + s * 640.0);
		c += mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.9, 0.75), fract(s * 53.1)) * step(k == 0 ? 0.9968 : 0.9982, s) * smoothstep(0.5, 0.08, length(fract(q) - 0.5)) * (0.45 + s) * guino * (k == 0 ? 1.0 : 1.7);
	}
	float v = texture(ruido, d.xz * 0.5 + d.y * 0.3).r * 0.7 + texture(ruido, d.zy * 1.7).g * 0.3;
	c += vec3(0.20, 0.15, 0.34) * smoothstep(0.42, 0.9, v) * smoothstep(0.42, 0.0, abs(d.y * 0.8 + d.x * 0.55 - 0.1)) * 0.30;
	COLOR = c;
}
