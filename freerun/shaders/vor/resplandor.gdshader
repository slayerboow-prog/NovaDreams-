shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Luz volumétrica de cartón: resplandor o rayos que miran a cámara.
uniform sampler2D hebras : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(1.0, 0.7, 0.35);
uniform float fuerza = 1.0;
uniform float rayos = 0.0;
uniform float reloj = 0.0;
uniform float dureza = 3.0;
uniform float humo = 0.0;                // 1: deshecho en volutas, como niebla encendida
void vertex() {
	vec3 e = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	c.xy += VERTEX.xy * e.xy;
	POSITION = PROJECTION_MATRIX * c;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0; float d = length(q);
	float b = pow(max(1.0 - d, 0.0), dureza);
	if (rayos > 0.0) {
		float a = atan(q.y, q.x) / 6.28318;
		float r = texture(hebras, vec2(a * 2.0 + reloj * 0.003, reloj * 0.012)).g * texture(hebras, vec2(a * 5.0 - reloj * 0.004, 0.3)).g;
		b *= mix(1.0, 0.25 + 1.6 * r, rayos);
	}
	if (humo > 0.0) {
		vec2 u = UV * vec2(0.42, 0.36) + color.gb; vec2 t = vec2(0.0, reloj * 0.004);
		float w = texture(hebras, u * 0.8 + t).b - 0.5;
		float n1 = texture(hebras, u + w * 0.16 + t).b, n2 = texture(hebras, u * 2.3 - w * 0.22 + t * 2.0).b;
		float vol = smoothstep(0.30, 0.85, n1 * 0.65 + n2 * 0.45);
		float fil = pow(max(1.0 - abs(n1 - n2) * 2.0, 0.0), 6.0);          // bordes brillantes de las volutas
		b *= mix(1.0, 0.18 + 1.5 * vol + 0.55 * fil * vol, humo);
	}
	ALBEDO = color * b * fuerza;
}
