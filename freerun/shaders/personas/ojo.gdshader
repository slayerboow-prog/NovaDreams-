shader_type spatial;
// El ojo: iris de fibras con fondo, pupila rasgada, borde oscuro y una córnea mojada. UV: disco con centro en la mirada.
uniform vec3 claro : source_color = vec3(0.45, 0.95, 0.86);
uniform vec3 medio : source_color = vec3(0.06, 0.55, 0.56);
uniform vec3 hondo : source_color = vec3(0.01, 0.13, 0.20);
uniform float brillo = 0.9;
uniform float pupila = 0.17;
varying vec3 loc;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec3 vt = normalize((inverse(mat3(TANGENT, BINORMAL, NORMAL))) * VIEW);
	vec2 d = (UV - 0.5) * 2.0;
	d -= vt.xy * 0.030 * smoothstep(0.26, 0.10, length(d));      // el iris queda por detrás de la córnea
	float a = length(d) * 3.14159;
	float az = atan(d.y, d.x);
	float fib = n(vec2(az * 9.0, a * 5.0)) * 0.6 + n(vec2(az * 24.0, a * 3.0)) * 0.4;
	vec3 c = mix(hondo, medio, smoothstep(0.25, 0.75, fib));
	c = mix(c, claro, smoothstep(0.40, 0.20, a) * (0.45 + 0.55 * fib));
	c *= 1.0 - 0.85 * smoothstep(0.46, 0.58, a);
	float pu = smoothstep(pupila - 0.03, pupila + 0.03, a + abs(d.x) * 1.1);
	c *= pu;
	float fuera = smoothstep(0.56, 0.63, a);
	ALBEDO = mix(c * 0.6, vec3(0.012, 0.012, 0.018), fuera);
	EMISSION = c * (1.0 - fuera) * brillo;
	ROUGHNESS = 0.04;
	SPECULAR = 0.7;
}
