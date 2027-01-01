shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Cinturilla del pantalón: sarga con dos filas de pespuntes y trabillas. UV.x vuelta a la cintura (m) · UV.y altura desde el borde de abajo (m)
uniform vec3 tinte : source_color = vec3(0.40, 0.39, 0.375);
uniform vec3 hilo : source_color = vec3(0.46, 0.44, 0.42);
uniform sampler2D trama : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float alto = 0.062;
void fragment() {
	vec2 p = UV;
	vec3 t = texture(trama, p * 14.0).rgb;
	float fino = clamp(1.0 - fwidth(p.y) / 0.0011, 0.0, 1.0);      // de lejos el pespunte se funde, no chispea
	float s1 = abs(p.y - 0.010), s2 = abs(p.y - (alto - 0.007));
	float fila = max(1.0 - smoothstep(0.0005, 0.0012, s1), 1.0 - smoothstep(0.0005, 0.0012, s2)) * step(0.30, fract(p.x / 0.0042)) * fino;
	float hundido = exp(-pow(min(s1, s2) / 0.0024, 2.0));
	float x = abs(abs(mod(p.x + 0.075, 0.15) - 0.075));      // una trabilla cada 15 cm, lejos del centro de delante
	float tr = 1.0 - smoothstep(0.0055, 0.0062, x), borde = exp(-pow((x - 0.0072) / 0.0016, 2.0));
	float arruga = sin(p.x * 61.0 + sin(p.x * 23.0) * 2.0) * 0.5 + 0.5;
	vec3 c = tinte * mix(0.86, 1.06, t.b) * (1.0 - 0.18 * hundido * (1.0 - tr)) * (1.0 - 0.45 * borde) * mix(1.0, 1.05, tr) * mix(0.94, 1.0, arruga);
	c *= mix(0.72, 1.0, smoothstep(0.0, 0.007, p.y)) * mix(0.82, 1.0, smoothstep(0.0, 0.004, alto - p.y));
	ALBEDO = mix(c, hilo, fila * (1.0 - tr) * 0.8);
	float dy = (p.y - 0.010) / 0.0024 * exp(-pow(s1 / 0.0024, 2.0)) + (p.y - (alto - 0.007)) / 0.0024 * exp(-pow(s2 / 0.0024, 2.0));
	float dx = sign(mod(p.x + 0.075, 0.15) - 0.075) * borde;
	NORMAL_MAP = vec3(vec2(0.5) + (t.rg - 0.5) * 0.7 + vec2(0.35 * dx + 0.05 * cos(p.x * 61.0), 0.16 * dy), 1.0);
	ROUGHNESS = 0.88;
	SPECULAR = 0.2;
}
