shader_type spatial;
render_mode ambient_light_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec4 K;
void vertex() { K = vec4(fract(UV2.x) / 0.98, UV2.y, floor(UV2.x) / 31.0, COLOR.a); VERTEX.y += 0.018 * sin(TIME * 2.1 + VERTEX.z * 2.3) * sin(UV.y * 1.6); }
void fragment() {
	float r = texture(ruido, UV * 0.21).r;
	float raya = smoothstep(0.46, 0.5, abs(fract(UV.x * 0.75) - 0.5) * 2.0);
	float hilo = 0.9 + 0.1 * sin(UV.x * 420.0) * sin(UV.y * 420.0);
	vec3 c = mix(vec3(0.72, 0.62, 0.45), vec3(0.018, 0.13, 0.36), raya) * hilo * (0.7 + 0.6 * r);
	c = mix(c, vec3(0.45, 0.38, 0.28), smoothstep(0.55, 0.8, texture(ruido, UV * 0.6).g) * 0.3);
	ALBEDO = c;
	BACKLIGHT = c * 0.7;
	EMISSION = c * COLOR.rgb * COLOR.rgb * 8.0 + c * K.r * 0.25;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
