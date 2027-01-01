shader_type spatial;
// Partícula de la transformación. tipo 0 = mota de luz (suma) · 1 = jirón de nebulosa negra (tapa) — el modo de mezcla lo pone render_mode
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tinte : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform float fuerza = 2.0;
uniform float con_nucleo = 1.0;
void vertex() {
	mat4 mv = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float t = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mv * mat4(vec4(t, 0, 0, 0), vec4(0, t, 0, 0), vec4(0, 0, t, 0), vec4(0, 0, 0, 1));
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float nucleo = smoothstep(0.34, 0.0, d) * con_nucleo;
	float halo = pow(max(1.0 - d, 0.0), 2.6);
	ALBEDO = (tinte.rgb * halo + mix(tinte.rgb, vec3(1.0, 0.96, 0.88), 0.35) * nucleo * 0.9) * COLOR.rgb * fuerza;
	ALPHA = clamp(halo + nucleo, 0.0, 1.0) * COLOR.a;
}
