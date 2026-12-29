shader_type spatial;
// Resplandor del PRECURSOR: siempre de cara a la cámara, suma luz y no tapa nada.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0]), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[0]), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 2.4);
	ALBEDO = vec3(0.12, 0.42, 1.0) * a * (0.3 + 0.05 * sin(TIME * 2.4));
}
