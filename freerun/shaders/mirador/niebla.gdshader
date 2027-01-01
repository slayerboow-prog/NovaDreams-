shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://shaders/mirador/revelado.gdshaderinc"
// Jirón de niebla que pasa despacio por el valle
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(0.70, 0.74, 0.80);
uniform float semilla = 0.0;
uniform float fuerza = 0.6;
void fragment() {
	vec2 p = UV - 0.5;
	float a = texture(ruido, UV * vec2(0.55, 0.30) + vec2(semilla + TIME * 0.0060, semilla * 2.3)).r * 0.55 + texture(ruido, UV * vec2(1.4, 0.8) + vec2(semilla * 3.0 - TIME * 0.010, 0.2)).g * 0.32 + texture(ruido, UV * vec2(3.6, 2.2) + vec2(TIME * 0.016, semilla)).b * 0.13;
	float b = smoothstep(0.5, 0.10, length(p * vec2(1.0, 1.0)));
	ALPHA = smoothstep(0.36, 0.72, a * (0.55 + 0.75 * b)) * b * fuerza;
	ALBEDO = sin_tono(mix(color * 0.78, color, smoothstep(0.7, 0.1, UV.y)));
}
