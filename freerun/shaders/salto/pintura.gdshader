shader_type spatial;
// Pared pintada de un piso: color liso con la mano del pintor, alguna mancha vieja y el grano del yeso.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec3 a = abs(wn);
	vec2 q = a.y > 0.6 ? wp.xz : (a.x > a.z ? wp.zy : wp.xy);
	float g = texture(ruido, q * 0.21).r;
	float f = texture(ruido, q * 3.1).g;
	float m = smoothstep(0.62, 0.9, texture(ruido, q * 0.07 + 0.3).b);
	ALBEDO = COLOR.rgb * (0.90 + 0.10 * g) * (0.97 + 0.03 * f) * (1.0 - m * 0.12);
	ROUGHNESS = 0.88;
	SPECULAR = 0.25;
	vec2 e = vec2(texture(ruido, q * 2.3).r, texture(ruido, q * 2.3 + 0.41).r) - 0.5;
	vec3 T = a.y > 0.6 ? vec3(1.0, 0.0, 0.0) : (a.x > a.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0));
	vec3 B = a.y > 0.6 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wn + (T * e.x + B * e.y) * 0.05), 0.0)).xyz);
}
