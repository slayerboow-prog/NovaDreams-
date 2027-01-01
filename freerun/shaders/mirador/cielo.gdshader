shader_type sky;
render_mode use_debanding;
#include "res://shaders/mirador/revelado.gdshaderinc"
// La isla entera vista desde el mirador. `frente`: lo que se mira (140° × 80°, a todo detalle); `vuelta`: lo demás.
uniform sampler2D frente : source_color, filter_linear;
uniform sampler2D vuelta : source_color, filter_linear, repeat_enable;
uniform sampler2D aguas : filter_linear;              // dónde cae agua
uniform sampler2D ruido : filter_linear, repeat_enable;
uniform vec4 campo = vec4(-1.2217305, 1.2217305, -0.6632251, 0.7330383);      // lo que abarca `frente`: de izquierda a derecha y de abajo arriba, en radianes
uniform vec4 calima = vec4(0.0);                      // bruma del horizonte: color y fuerza
uniform float giro = 0.0;                             // hacia dónde queda el Templo
void sky() {
	float lo = atan(EYEDIR.x, -EYEDIR.z) - giro; lo -= TAU * round(lo / TAU); float la = asin(clamp(EYEDIR.y, -1.0, 1.0));
	vec2 u = vec2((lo - campo.x) / (campo.y - campo.x), (campo.w - la) / (campo.w - campo.z));
	vec2 b = smoothstep(vec2(0.0), vec2(0.06, 0.05), u) * smoothstep(vec2(0.0), vec2(0.06, 0.05), 1.0 - u);
	float k = b.x * b.y;
	vec3 c = vec3(0.0);
	if (k < 1.0) { c = textureLod(vuelta, vec2(lo / TAU + 0.5, 0.5 - la / PI), 0.0).rgb; }
	if (k > 0.0) {
		vec3 f = textureLod(frente, u, 0.0).rgb;
		if (!AT_CUBEMAP_PASS) {
			// las cascadas corren
			float m = textureLod(aguas, u, 0.0).r;
			if (m > 0.02) {
				float h = textureLod(ruido, vec2(u.x * 150.0, u.y * 16.0 - TIME * 0.35), 0.0).r * 0.6 + textureLod(ruido, vec2(u.x * 320.0 + 0.4, u.y * 34.0 - TIME * 0.80), 0.0).g * 0.5;
				f *= mix(1.0, 0.80 + 0.34 * smoothstep(0.35, 0.75, h), m);
			}
			// el haz respira, y las nubes de alrededor con él
			float d = abs(lo) * 57.2958;
			float s = smoothstep(0.30, 0.45, la);
			f += vec3(1.0, 0.62, 0.28) * s * (exp(-d * d * 7.0) * 0.16 + exp(-d * 0.8) * 0.03) * (0.5 + 0.5 * sin(TIME * 1.7) * 0.6 + 0.4 * sin(TIME * 0.63));
		}
		c = mix(c, f, k);
	}
	c = mix(c, calima.rgb, calima.a * (1.0 - smoothstep(0.02, 0.20, la)) * smoothstep(-0.5, -0.1, la));
	COLOR = sin_tono(c);
}
