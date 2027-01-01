shader_type spatial;
// Rastro de un ojo. oscura 0 = hilo de luz dorada · 1 = hilo negro con el borde violeta
render_mode unshaded, fog_disabled, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float oscura = 0.0;
void fragment() {
	float c = abs(UV.y - 0.5) * 2.0;
	float vida = COLOR.a;
	float hilo = smoothstep(0.42, 0.0, c);
	float halo = pow(max(1.0 - c, 0.0), 1.8);
	vec3 oro = vec3(0.85, 0.38, 0.05) * halo * 2.6 + vec3(1.0, 0.64, 0.24) * hilo * 3.2;
	float borde = smoothstep(0.25, 0.6, c) * smoothstep(1.0, 0.72, c);
	vec3 negro = vec3(0.004, 0.0, 0.008) + vec3(0.55, 0.10, 1.0) * borde * 1.7;
	ALBEDO = mix(oro, negro, oscura);
	ALPHA = mix(clamp(halo * 0.9 + hilo, 0.0, 1.0), smoothstep(1.0, 0.55, c), oscura) * vida;
}
