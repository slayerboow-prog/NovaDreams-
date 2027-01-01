shader_type spatial;
render_mode cull_disabled;
// Valla metálica de parque o de colegio: barrotes verticales y dos travesaños recortados sobre un plano (UV.y = altura)
varying vec3 wp; varying vec3 wn; varying float d;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); d = distance(wp, CAMERA_POSITION_WORLD); }
void fragment() {
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), wn)); float x = dot(wp, t), y = 1.0 - UV.y;
	float px = max(fwidth(x), 0.0005); float gx = abs(fract(x / 0.13) - 0.5) * 0.13; float k = step(gx, 0.010 + px * 0.35);
	k = max(k, step(abs(y - 0.10), 0.014)); k = max(k, step(abs(y - 0.90), 0.014));
	float tr = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5); k = mix(k, step(tr, 0.24), smoothstep(12.0, 45.0, d));      // de lejos los barrotes no caben en un píxel: velo ligero
	if (k < 0.5) discard;
	ALBEDO = COLOR.rgb; ROUGHNESS = 0.5; METALLIC = 0.25; if (!FRONT_FACING) NORMAL = -NORMAL;
}
