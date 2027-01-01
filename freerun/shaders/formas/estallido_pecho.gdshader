shader_type spatial;
// El brillo que le sale del pecho: corazón blanco que se come el cuerpo, rayos que giran y halo del color de la fusión
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
uniform float fuerza = 0.0;
uniform float tam = 1.0;
uniform float abre = 0.0;                  // 0 naciendo · 1 estallido
uniform vec3 luz_a : source_color = vec3(1.0, 0.62, 0.20);
uniform vec3 luz_b : source_color = vec3(1.0, 0.62, 0.20);
uniform float reloj = 0.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
void vertex() {
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	c.xy += (UV - 0.5) * vec2(1.0, -1.0) * tam;
	POSITION = PROJECTION_MATRIX * c;
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0; float r = length(p), an = atan(p.y, p.x);
	float n = texture(ruido, p * 0.35 + vec2(reloj * 0.10, -reloj * 0.07)).r;
	float ray = texture(ruido, vec2(an / 6.2832 * 3.0 + reloj * 0.05, reloj * 0.06)).r * 0.6 + texture(ruido, vec2(an / 6.2832 * 8.0 - reloj * 0.08, 0.4 + reloj * 0.05)).r * 0.4;
	float rayos = smoothstep(0.46, 0.80, ray) * pow(max(1.0 - r, 0.0), 1.6) * smoothstep(0.02, 0.20, r);
	float rr = r + (n - 0.5) * 0.16;
	float nucleo = smoothstep(0.30, 0.06, rr), carne = smoothstep(0.52, 0.10, rr);
	float halo = pow(max(1.0 - r, 0.0), 3.0);
	float cruz = exp(-abs(p.y) * 46.0) * pow(max(1.0 - abs(p.x), 0.0), 2.0) + exp(-abs(p.x) * 60.0) * pow(max(1.0 - abs(p.y), 0.0), 2.5) * 0.7;
	vec3 luz = mix(luz_a, luz_b, smoothstep(-0.35, 0.35, p.x + (n - 0.5) * 0.6));
	vec3 c = vec3(1.0) * nucleo * 1.6 + mix(luz, vec3(1.0), 0.45) * carne * 0.8 + luz * (halo * 1.1 + rayos * (1.4 + abre)) + mix(luz, vec3(1.0), 0.6) * cruz * (0.5 + abre);
	ALBEDO = c * fuerza; ALPHA = 1.0;
}
