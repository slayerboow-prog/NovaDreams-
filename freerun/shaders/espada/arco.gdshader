shader_type spatial;
// El arco que deja el corte: una media luna que nace ancha en la hoja y se afila hacia la punta mientras se apaga.
// UV.x edad (0 recién cortado, 1 viejo) · UV.y 0 dentro, 1 punta · UV2.x recorrido en metros
render_mode unshaded, fog_disabled, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 luz_a : source_color = vec3(1.0, 0.72, 0.34);
uniform vec3 luz_b : source_color = vec3(0.62, 0.34, 1.0);
uniform float fuerza = 1.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
void fragment() {
	float e = UV.x, v = UV.y;
	float n = texture(ruido, vec2(UV2.x * 0.16 - TIME * 0.25, v * 1.6)).r, h = texture(ruido, vec2(UV2.x * 0.05, v * 7.0 + 0.4)).r;
	float dentro = e * 0.86;                                            // el borde de dentro sube hacia la punta con la edad: media luna
	float cuerpo = smoothstep(dentro, dentro + 0.30, v + (n - 0.5) * 0.22) * smoothstep(1.0, 0.965, v);
	float canto = exp(-pow((v - 0.955) / 0.030, 2.0));
	float hilos = smoothstep(0.52, 0.80, h) * cuerpo;
	float vida = pow(1.0 - e, 1.35);
	vec3 tono = mix(luz_b, luz_a, smoothstep(0.35, 0.95, v + 0.25 * (n - 0.5)));
	vec3 c = tono * cuerpo * (0.34 + 0.35 * n) + tono * hilos * 0.55 + mix(tono, vec3(1.0, 0.97, 0.92), 0.75) * (canto * 1.25 + cuerpo * smoothstep(0.25, 0.0, e) * 0.50);
	float a = cuerpo * 0.34 + canto * 0.55;
	c *= vida * fuerza * COLOR.a; a *= vida * fuerza * COLOR.a;
	ALBEDO = c; ALPHA = clamp(a, 0.0, 1.0);
}
