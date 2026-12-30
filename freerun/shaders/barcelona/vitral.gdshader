shader_type spatial;
uniform float encendido = 1.0;
uniform float claro = 0.0;       // 1: vidrio emplomado sin color (palacios)
// Vidriera: plomos en rombo y vidrios de color, con algo de luz de dentro
varying vec3 wp; varying vec3 wn;
float az(vec2 p) { return fract(sin(dot(p, vec2(27.17, 91.7))) * 4373.7); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = MODEL_NORMAL_MATRIX * NORMAL; }
void fragment() {
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), wn)); vec2 p = vec2(dot(wp, t), wp.y) * vec2(4.4, 3.0); vec2 g = vec2(p.x + p.y, p.x - p.y); vec2 id = floor(g); vec2 f = abs(fract(g) - 0.5);
	float pl = smoothstep(0.42, 0.47, max(f.x, f.y)); float r = az(id);
	vec3 c = 0.30 + 0.30 * cos(6.283 * (vec3(0.02, 0.36, 0.62) + floor(r * 5.0) / 5.0)); c = mix(vec3(dot(c, vec3(0.33))), c, 0.62) * vec3(0.80, 0.66, 0.58); c = mix(c, vec3(0.34, 0.27, 0.16), step(0.45, az(id + 3.0)));
	c = mix(c, vec3(0.10, 0.115, 0.12) * (0.7 + 0.6 * r), claro);
	float d = smoothstep(30.0, 70.0, length(VERTEX)); c = mix(c * (1.0 - pl), vec3(0.09, 0.10, 0.14), d);
	float fr = pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 3.0);
	ALBEDO = c * 0.5 + vec3(0.30, 0.40, 0.52) * fr * 0.5; EMISSION = c * mix(0.35, 1.0, encendido) * mix(0.22, 1.05, step(0.55, fract(floor(wp.y / 3.2) * 0.37 + floor(dot(wp, t) / 2.6) * 0.61))); ROUGHNESS = 0.25; SPECULAR = 0.5;
}
