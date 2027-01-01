shader_type spatial;
// El suelo que pisa: resplandor y, en el modo dominado, grietas encendidas que se abren desde los pies
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fuerza = 0.0;
uniform float dominado = 0.0;
uniform float oscura = 0.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0; float r = length(p);
	float a = atan(p.y, p.x);
	float n1 = texture(ruido, w.xz * 0.33).r - 0.5, n2 = texture(ruido, w.xz * 0.95 + 0.37).r - 0.5;
	float g = exp(-pow(abs(n1 + n2 * 0.22) * 60.0, 2.0)) + 0.7 * exp(-pow(abs(n2 + n1 * 0.3) * 48.0, 2.0)) * smoothstep(0.75, 0.15, r);
	float halo_g = exp(-pow(abs(n1 + n2 * 0.22) * 15.0, 2.0));
	float llega = smoothstep(1.0, 0.35, r);
	float pulso = 0.7 + 0.5 * sin(r * 11.0 - TIME * 5.5);
	vec3 c1 = mix(vec3(0.80, 0.31, 0.030), vec3(0.45, 0.07, 1.0), oscura), c2 = mix(vec3(1.0, 0.60, 0.19), vec3(0.90, 0.62, 1.0), oscura);
	vec3 c = c1 * pow(max(1.0 - r, 0.0), 2.4) * mix(0.30, 0.42, dominado) + (c2 * g * 1.3 + c1 * halo_g * 0.45) * llega * pulso * dominado;
	ALBEDO = c * fuerza;
	ALPHA = 1.0;
}
