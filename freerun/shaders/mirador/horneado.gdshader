shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, fog_disabled, cull_back;
#include "res://shaders/mirador/revelado.gdshaderinc"
// Piedra con la luz ya puesta. Del sol del juego solo recibe la sombra de quien pasa.
uniform sampler2D lamina : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D detalle : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float escala = 0.5;
uniform float fuerza = 0.8;
uniform vec3 bruma : source_color = vec3(0.50, 0.56, 0.66);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
uniform float base_y = 0.0;
void fragment() {
	vec3 c = texture(lamina, UV).rgb;
	// la lámina no da para un palmo: de cerca, el grano de una foto de la misma piedra
	float cerca = 1.0 - smoothstep(9.0, 30.0, length(VERTEX));
	if (cerca > 0.0) {
		vec3 a = abs(normalize(cross(dFdx(wp), dFdy(wp)))); vec2 q = a.y > 0.6 ? wp.xz : (a.x > a.z ? vec2(wp.z, -wp.y) : vec2(wp.x, -wp.y));
		float f = dot(texture(detalle, q * escala).rgb, vec3(0.3, 0.6, 0.1)) / max(dot(textureLod(detalle, q * escala, 8.0).rgb, vec3(0.3, 0.6, 0.1)), 0.05);
		float g = texture(ruido, q * 1.7).r - 0.5;
		c *= mix(1.0, clamp(f * (1.0 + g * 0.35), 0.35, 1.9), cerca * fuerza);
	}
	// lo de abajo se pierde en la niebla del valle
	float h = wp.y - base_y; float n = texture(ruido, wp.xz * 0.02 + TIME * 0.004).r;
	c = mix(c, bruma, (1.0 - smoothstep(-11.0, -2.5, h + (n - 0.5) * 5.0)) * 0.96);
	ALBEDO = sin_tono(c);
	ROUGHNESS = 1.0;
}
void light() { if (LIGHT_IS_DIRECTIONAL) { DIFFUSE_LIGHT += vec3(mix(0.34, 1.0, ATTENUATION)); } }
