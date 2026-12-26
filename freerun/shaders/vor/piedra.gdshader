shader_type spatial;
render_mode ambient_light_disabled;
// Piedra de las ruinas suspendidas: textura de roca por tres caras, cantos gastados y contraluz dorado de VOR.
uniform sampler2D ta : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D na : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float escala = 0.22;
uniform float lejania = 0.0;             // 0 a tus pies … 1 perdida en la calima
uniform vec3 calima : source_color = vec3(0.42, 0.24, 0.12);
varying vec3 q; varying vec3 no; varying vec3 wn; varying vec3 wp;
void vertex() { vec3 e = vec3(length(MODEL_MATRIX[0].xyz)); q = VERTEX * e; no = NORMAL; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 w = pow(abs(no), vec3(5.0)); w /= w.x + w.y + w.z; vec3 p = q * escala;
	vec3 c = texture(ta, p.zy).rgb * w.x + texture(ta, p.xz).rgb * w.y + texture(ta, p.xy).rgb * w.z;
	vec3 c2 = texture(ta, p.zy * 0.23).rgb * w.x + texture(ta, p.xz * 0.23).rgb * w.y + texture(ta, p.xy * 0.23).rgb * w.z;
	vec2 m = (texture(na, p.zy).xy - 0.5) * w.x + (texture(na, p.xz).xy - 0.5) * w.y + (texture(na, p.xy).xy - 0.5) * w.z;
	float lum = dot(c, vec3(0.33)) * (0.80 + 0.7 * dot(c2, vec3(0.33)));
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 N = normalize(wn + (abs(wn.y) > 0.6 ? vec3(m.x, 0.0, m.y) : vec3(m.x * wn.z, m.y, -m.x * wn.x)) * 1.5);
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	ALBEDO = mix(vec3(lum), c * 1.1, 0.25) * vec3(0.84, 0.78, 0.76) * 0.46;
	ROUGHNESS = 0.92; SPECULAR = 0.25;
	float f = pow(1.0 - clamp(dot(N, V), 0.0, 1.0), 3.5);
	EMISSION = ALBEDO * (vec3(0.34, 0.29, 0.34) * (0.6 + 0.4 * N.y) + vec3(0.60, 0.38, 0.22) * clamp(-N.z * 0.5 + 0.5, 0.0, 1.0)) + vec3(1.0, 0.6, 0.25) * f * 0.75 * clamp(-N.z + 0.5, 0.0, 1.0);
	EMISSION = mix(EMISSION, calima * 0.75, lejania); ALBEDO *= 1.0 - lejania;
}
