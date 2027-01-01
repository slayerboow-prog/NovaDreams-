shader_type spatial;
// El cuerpo durante una transformación de ORIGINS: una capa sobre la piel, la ropa y el pelo que avanza desde el pecho.
// oscura 0 = ancestral (blanco y oro, con vetas de luz) · 1 = materia oscura (negro con una nebulosa violeta dentro)
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_burley;
uniform float k : hint_range(0.0, 1.0) = 0.0;
uniform float oscura : hint_range(0.0, 1.0) = 0.0;
uniform float pulso = 0.0;
uniform vec3 pecho = vec3(0.0);
uniform float escala_uv = 3.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D hebras : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform float con_hebras = 0.0;
uniform float es_ojo = 0.0;
uniform float cubre = 0.93;              // la piel deja pasar algo más: se reconocen los rasgos
uniform float delante = 0.004;            // m: la ropa y el pelo dibujan su profundidad adelantada y se mueven aparte; la capa va por encima
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; VERTEX += NORMAL * 0.0012;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * v;
	vec4 q = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - delante / max(length(v.xyz), 0.2)), 1.0);
	p.z = q.z / q.w * p.w;
	POSITION = p;
}
void fragment() {
	float pelo = mix(1.0, texture(hebras, UV).g, con_hebras);
	float n1 = texture(ruido, UV * escala_uv + vec2(0.0, -TIME * 0.05)).r;
	float n2 = texture(ruido, UV * escala_uv * 2.3 + vec2(TIME * 0.035, TIME * 0.02)).r;
	float borde = k * 2.35 - distance(w, pecho) + (n1 - 0.5) * 0.34;      // la transformación se come el cuerpo desde el pecho
	float m = smoothstep(0.0, 0.05, borde) * step(0.001, k);
	float quema = m * (1.0 - smoothstep(0.05, 0.22, borde));
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	float n0 = texture(ruido, UV * escala_uv * 0.45 + vec2(TIME * 0.012, 0.0)).r;
	float veta = 1.0 - smoothstep(0.0, 0.030, abs(n0 - 0.5 + (n1 - 0.5) * 0.34));      // grietas finas por las que sale la luz
	float halo_v = 1.0 - smoothstep(0.0, 0.16, abs(n0 - 0.5 + (n1 - 0.5) * 0.28));
	// ancestral
	float pliegue = smoothstep(0.15, 0.85, n2);
	vec3 perla = mix(vec3(0.80, 0.56, 0.20), mix(vec3(0.70, 0.64, 0.52), vec3(0.78, 0.76, 0.71), pliegue), smoothstep(0.26, 0.47, n0));      // mármol blanco; el oro solo asoma junto a las grietas
	vec3 luz_a = vec3(1.0, 0.56, 0.10) * (veta * (2.3 + 1.5 * pulso) + halo_v * 0.20) + vec3(1.0, 0.66, 0.22) * fr * 0.95;
	// oscura: la nebulosa va pegada a la pantalla, así parece que el cuerpo es una ventana al vacío
	vec2 s = SCREEN_UV * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0) * 2.1;
	float g1 = texture(ruido, s + vec2(TIME * 0.02, -TIME * 0.03)).r;
	float g2 = texture(ruido, s * 2.7 - vec2(TIME * 0.05, 0.0)).r;
	float nube = smoothstep(0.50, 0.86, g1 * 0.62 + g2 * 0.38);
	float estrella = smoothstep(0.80, 0.86, texture(ruido, s * 9.0).r);
	vec3 luz_o = mix(vec3(0.16, 0.02, 0.42), vec3(0.72, 0.14, 0.95), g2) * nube * (1.15 + 0.8 * pulso) + vec3(0.9, 0.8, 1.0) * estrella * 0.9
		+ vec3(0.52, 0.10, 1.0) * fr * 1.9 + vec3(0.45, 0.06, 0.85) * veta * 0.35;
	ALBEDO = mix(perla, vec3(0.010, 0.005, 0.018), oscura);
	ROUGHNESS = mix(0.36, 0.85, oscura);
	SPECULAR = mix(0.5, 0.08, oscura);
	METALLIC = 0.0;
	vec3 canto = mix(vec3(1.0, 0.82, 0.38), vec3(0.75, 0.22, 1.0), oscura);
	EMISSION = mix(luz_a, luz_o, oscura) + canto * quema * 5.0;
	EMISSION = mix(EMISSION, mix(vec3(6.0, 4.4, 1.5), vec3(3.2, 0.9, 5.5), oscura), es_ojo);
	ALPHA = m * mix(cubre, 0.965, oscura) * smoothstep(0.25, 0.45, pelo);
}
