shader_type spatial;
render_mode cull_disabled;
// Valla metálica de parque o de colegio: barrotes verticales y dos travesaños recortados sobre un plano (UV.y = altura)
varying vec3 wp; varying vec3 wn; varying float d;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); d = distance(wp, CAMERA_POSITION_WORLD); }
void fragment() {
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), wn)); float x = dot(wp, t), y = 1.0 - UV.y;
	float px = max(fwidth(x), 0.0005); float gx = abs(fract(x / 0.13) - 0.5) * 0.13; float k = step(gx, 0.010 + px * 0.35);
	k = max(k, step(abs(y - 0.10), 0.014)); k = max(k, step(abs(y - 0.90), 0.014));
	float lj = smoothstep(12.0, 42.0, d); float tr = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))); k = mix(k, step(tr, mix(0.26, 0.13, smoothstep(40.0, 110.0, d))), lj);      // de lejos los barrotes no caben en un píxel: velo ligero y regular
	if (k < 0.5) discard;
	ALBEDO = mix(COLOR.rgb, vec3(0.34, 0.35, 0.36), 0.55 * lj); ROUGHNESS = 0.5; METALLIC = 0.25; if (!FRONT_FACING) NORMAL = -NORMAL;
}
