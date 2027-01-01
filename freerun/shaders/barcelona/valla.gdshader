shader_type spatial;
render_mode cull_disabled;
// Valla metálica de parque o de colegio: barrotes verticales y dos travesaños recortados sobre un plano (UV.y = altura)
varying vec3 wp; varying vec3 wn; varying float d;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); d = distance(wp, CAMERA_POSITION_WORLD); }
void fragment() {
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), wn)); float x = dot(wp, t), y = 1.0 - UV.y;
	float px = max(fwidth(x), 0.0005), py = max(fwidth(y), 0.0005); float lj = smoothstep(12.0, 42.0, d);      // de lejos, menos barrotes y de un píxel largo: nunca una trama de puntos
	float se = 0.13 * exp2(ceil(max(0.0, log2(px * 4.0 / 0.13)))); float gx = abs(fract(x / se) - 0.5) * se; float k = step(gx, max(0.010, px * 0.55)) * step(se, 1.1);
	k = max(k, step(abs(y - 0.10), max(0.014, py * 0.5))); k = max(k, step(abs(y - 0.90), max(0.014, py * 0.5)));
	if (k < 0.5) discard;
	ALBEDO = mix(COLOR.rgb, vec3(0.34, 0.35, 0.36), 0.55 * lj); ROUGHNESS = 0.5; METALLIC = 0.25; if (!FRONT_FACING) NORMAL = -NORMAL;
}
