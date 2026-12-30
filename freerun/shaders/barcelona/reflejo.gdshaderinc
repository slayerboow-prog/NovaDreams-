// Lo que refleja un coche: suelo de adoquín, fachadas en el horizonte y el cielo fotografiado (sin sondas: sirve en el móvil)
uniform sampler2D cielo : filter_linear_mipmap, repeat_enable;
uniform float fuerza_cielo = 1.05;
uniform vec3 aire = vec3(0.80, 0.82, 0.88);
vec3 entorno(vec3 r, float lod) {
	float az = atan(r.x, -r.z);
	vec3 c = min(textureLod(cielo, vec2(az / TAU + 0.5, acos(clamp(r.y, -1.0, 1.0)) / PI), lod).rgb, vec3(5.0)) * fuerza_cielo;
	float a = az * 5.0; float casas = 0.20 + 0.07 * sin(floor(a) * 12.9) + 0.05 * sin(floor(a * 2.3) * 7.7);
	float e = 0.012 + lod * 0.02;
	vec3 muro = aire * mix(0.38, 0.95, clamp(r.y / 0.25, 0.0, 1.0)) * vec3(1.0, 0.90, 0.76) * (0.90 + 0.10 * sin(a * 1.7));
	vec3 su = aire * vec3(0.60, 0.57, 0.53) * mix(1.0, 0.30, clamp(-r.y * 1.4, 0.0, 1.0));
	return mix(su, mix(muro, c, smoothstep(casas - e, casas + e, r.y)), smoothstep(-e, e, r.y));
}
