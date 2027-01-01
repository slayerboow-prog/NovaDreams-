shader_type spatial;
// El destello de un corte que toca: un tajo de luz cruzado, estrella y anillo. Mira siempre a la cámara.
render_mode unshaded, fog_disabled, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
uniform float edad = 1.0;                  // 0..1
uniform float angulo = 0.0;
uniform float gordo = 0.0;
uniform vec3 luz : source_color = vec3(1.0, 0.66, 0.28);
void vertex() {
	float esc = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * esc, INV_VIEW_MATRIX[1] * esc, INV_VIEW_MATRIX[2] * esc, MODEL_MATRIX[3]);
}
float rayo(vec2 p, float a, float largo, float fino) {
	vec2 q = vec2(cos(a) * p.x + sin(a) * p.y, -sin(a) * p.x + cos(a) * p.y);
	float k = clamp(1.0 - abs(q.x) / largo, 0.0, 1.0);
	return k * k * exp(-pow(q.y / max(fino * k, 0.002), 2.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float d = length(p);
	float k = 1.0 - edad, ab = 1.0 - pow(1.0 - edad, 3.0);
	float tajo = rayo(p, angulo, 0.35 + 0.65 * ab, 0.055 * k + 0.008) * 2.2;
	float est = (rayo(p, angulo + 1.25, 0.50 * ab + 0.15, 0.030 * k) + rayo(p, angulo - 1.05, 0.38 * ab + 0.12, 0.024 * k) + rayo(p, angulo + 2.2, 0.30 * ab, 0.018 * k)) * 1.3;
	float bola = exp(-d * d * (26.0 + 70.0 * edad)) * 1.4;
	float an = exp(-pow((d - 0.20 - 0.58 * ab) / (0.030 * k + 0.004), 2.0)) * (0.35 + 0.65 * gordo);
	float halo = exp(-d * d * 7.0) * 0.30;
	float f = k * smoothstep(1.0, 0.85, d);
	vec3 c = (mix(luz, vec3(1.0), 0.78) * (tajo + est + bola) + luz * (an + halo + (tajo + bola) * 0.5)) * f;
	ALBEDO = c; ALPHA = clamp((tajo + est + bola) * 0.6 + an * 0.3, 0.0, 1.0) * f;
}
