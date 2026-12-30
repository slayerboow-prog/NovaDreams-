shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Mar de niebla que tapa el abismo: bancos que se mueven despacio, encendidos por el sol y oscuros en los valles
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 luz = vec3(1.0, 0.78, 0.55);
uniform vec3 sombra = vec3(0.30, 0.26, 0.42);
uniform vec3 sol = vec3(0.0, 0.3, -1.0);
uniform float radio = 600.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = wp.xz * 0.004;
	float n = texture(ruido, q + TIME * 0.0016).r * 0.55 + texture(ruido, q * 2.6 - TIME * 0.0022).g * 0.30 + texture(ruido, q * 7.0 + TIME * 0.004).b * 0.15;
	vec3 V = normalize(wp - CAMERA_POSITION_WORLD);
	float s = pow(max(dot(V, normalize(sol)), 0.0), 3.0);
	vec3 c = mix(sombra, luz, smoothstep(0.30, 0.78, n)) + luz * s * 0.6;
	float lejos = length(wp.xz - CAMERA_POSITION_WORLD.xz);
	ALBEDO = c;
	ALPHA = clamp(smoothstep(0.12, 0.55, n) * 0.96 + 0.25, 0.0, 1.0) * smoothstep(radio, radio * 0.6, lejos);
}
