shader_type sky;
// Cielo cargado de bruma: blanco quemado en el horizonte, verde azulado arriba, nubes largas
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 alto = vec3(0.045, 0.105, 0.150);
uniform vec3 medio = vec3(0.20, 0.33, 0.38);
uniform vec3 bajo = vec3(1.05, 0.93, 0.78);
uniform vec3 suelo = vec3(0.05, 0.07, 0.085);
void sky() {
	float y = EYEDIR.y;
	vec3 c = mix(bajo, medio, smoothstep(0.0, 0.30, y));
	c = mix(c, alto, smoothstep(0.22, 0.85, y));
	float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	c += vec3(1.0, 0.74, 0.46) * (pow(s, 5.0) * 0.55 + pow(s, 60.0) * 1.6) * (1.0 - smoothstep(0.35, 0.9, y));
	if (y > 0.01) {
		vec2 q = EYEDIR.xz / (y + 0.16) * 0.16 + TIME * 0.0006;
		float n = texture(ruido, q).r * 0.6 + texture(ruido, q * 2.7 + 0.3).g * 0.4;
		float k = smoothstep(0.46, 0.74, n) * smoothstep(0.02, 0.2, y);
		c = mix(c, mix(vec3(0.15, 0.20, 0.235), vec3(1.0, 0.86, 0.70), pow(s, 3.0) * 0.7 + (1.0 - smoothstep(0.0, 0.5, y)) * 0.35), k * 0.8);
	}
	c = mix(suelo, c, smoothstep(-0.12, 0.02, y));
	COLOR = c;
}
