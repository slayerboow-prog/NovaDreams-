shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, diffuse_lambert_wrap;
// Hojas: carta escaneada, sombra propia de la copa, luz que atraviesa y viento.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 cielo = vec3(0.41, 0.465, 0.54);
varying vec4 K;
varying float tono;
void vertex() {
	K = vec4(fract(UV2.x) / 0.98, UV2.y, floor(UV2.x) / 31.0, COLOR.a);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float a = TIME * 1.3 + w.x * 0.35 + w.z * 0.27;
	VERTEX += vec3(sin(a) + 0.4 * sin(a * 2.7 + w.y), 0.25 * sin(a * 1.7), cos(a * 0.8)) * 0.035 * K.r;
	NORMAL = normalize(NORMAL);
}
void fragment() {
	vec4 t = texture(tex, UV);
	vec3 c = t.rgb * mix(vec3(1.30, 1.22, 0.52), vec3(0.86, 1.14, 0.56), K.b);
	c *= 0.8 + 0.45 * fract(K.b * 7.31);
	float ao = K.g;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz * (FRONT_FACING ? 1.0 : -1.0)), 0.0)).xyz);
	ALBEDO = c * mix(0.45, 1.0, ao);
	BACKLIGHT = c * vec3(0.55, 0.6, 0.2) * ao;
	EMISSION = c * cielo * ao * 1.9;
	ROUGHNESS = 0.75;
	SPECULAR = 0.2;
	vec2 s = vec2(textureSize(tex, 0)) * UV;
	float lod = clamp(0.5 * log2(max(dot(dFdx(s), dFdx(s)), dot(dFdy(s), dFdy(s)))), 0.0, 5.0);
	ALPHA = t.a * (1.0 + lod * 0.04);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
}
