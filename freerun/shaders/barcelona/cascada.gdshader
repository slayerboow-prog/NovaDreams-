shader_type spatial;
render_mode cull_disabled;
// Cortina de agua que cae: hilos verticales de espuma que bajan a distinta velocidad sobre agua translúcida
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), wn) + vec3(1e-4)); float x = abs(wn.y) > 0.6 ? wp.x + wp.z : dot(wp, t);
	float a = texture(ruido, vec2(x * 0.55, wp.y * 0.055 + TIME * 0.42)).r; float b = texture(ruido, vec2(x * 1.7 + 0.3, wp.y * 0.11 + TIME * 0.70)).g; float f = smoothstep(0.42, 0.86, a * 0.42 + b * 0.40 + texture(ruido, vec2(x * 4.1, wp.y * 0.30 + TIME * 1.1)).b * 0.25);
	ALBEDO = mix(vec3(0.30, 0.31, 0.28), vec3(0.74, 0.77, 0.78), f); ALPHA = mix(0.50, 0.80, f); ROUGHNESS = 0.35; SPECULAR = 0.4; EMISSION = vec3(0.05) * f;
}
