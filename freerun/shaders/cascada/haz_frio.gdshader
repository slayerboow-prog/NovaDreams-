shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Haz de claridad que baja del techo, con polvo dentro. Va en planos cruzados; se borra visto de canto y por los bordes.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 tono : source_color = vec3(0.42, 0.58, 0.80);
uniform float fuerza = 0.30;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float lado = smoothstep(0.0, 0.5, UV.x) * smoothstep(1.0, 0.5, UV.x);
	float largo = smoothstep(1.0, 0.25, UV.y) * smoothstep(0.0, 0.04, UV.y);
	float canto = pow(abs(dot(normalize(NORMAL), VIEW)), 1.5);
	float n = texture(ruido, vec2(UV.x * 0.9 + TIME * 0.01, wp.y * 0.05 - TIME * 0.015)).r;
	float cerca = smoothstep(0.8, 4.0, length(VERTEX));
	ALBEDO = tono * fuerza * lado * lado * largo * canto * (0.55 + 0.9 * n) * cerca;
}
