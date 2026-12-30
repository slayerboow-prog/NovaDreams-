shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Cejas y pestañas del atleta: van con la piel cuando la cara gesticula o parpadea.
uniform sampler2D color : source_color, filter_linear_mipmap;
uniform vec4 tono : source_color = vec4(0.17, 0.125, 0.10, 0.9);
#include "res://shaders/atleta_cara.gdshaderinc"
void vertex() {
	if (hay_cara > 0.5) {
		vec3 o = (a_reposo * vec4(VERTEX, 1.0)).xyz;
		VERTEX += mat3(de_reposo) * cara_gen(o, vec3(0.0, -1.0, 0.0));
	}
}
void fragment() {
	vec4 t = texture(color, UV);
	ALBEDO = t.rgb * tono.rgb;
	ALPHA = t.a * tono.a;
	ROUGHNESS = 0.8;
	SPECULAR = 0.1;
}
