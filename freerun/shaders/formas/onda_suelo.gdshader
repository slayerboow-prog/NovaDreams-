shader_type spatial;
// La onda expansiva por el suelo: un frente de luz fino, el barrido detrás y grietas de energía que se apagan
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float avance = 0.0;                // 0..1 del radio
uniform float fuerza = 1.0;
uniform vec3 luz_a : source_color = vec3(1.0, 0.62, 0.20);
uniform vec3 luz_b : source_color = vec3(1.0, 0.62, 0.20);
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0; float r = length(p), an = atan(p.y, p.x) / 6.2832;
	float n = texture(ruido, p * 2.2).r, e = texture(ruido, vec2(an * 9.0, r * 0.5 - avance * 0.5)).r;
	float fr = avance * 0.94 + (n - 0.5) * 0.035;
	float canto = exp(-pow((r - fr) / 0.014, 2.0)) + 0.5 * exp(-pow((r - fr + 0.05) / 0.010, 2.0));
	float cola = smoothstep(fr - 0.38, fr, r) * step(r, fr) * (0.25 + 0.9 * smoothstep(0.45, 0.75, e));
	float gri = exp(-pow((n - 0.5) * 42.0, 2.0)) * step(r, fr) * smoothstep(0.0, 0.15, r);
	vec3 luz = mix(luz_a, luz_b, step(0.5, fract(an * 3.0 + e * 0.6)));
	ALBEDO = (mix(luz, vec3(1.0), 0.7) * canto * 2.2 + luz * (cola * 0.9 + gri * 0.9)) * fuerza * smoothstep(1.0, 0.90, r); ALPHA = 1.0;
}
