shader_type canvas_item;
render_mode blend_add;
// Luz detrás del emblema: haces que giran despacio, núcleo y onda de choque.
uniform vec4 color : source_color = vec4(0.13, 0.75, 1.0, 1.0);
uniform vec4 color2 : source_color = vec4(1.0, 0.77, 0.0, 1.0);
uniform float haces = 1.0;
uniform float nucleo = 1.0;
uniform float onda = -1.0;            // 0..1
uniform float t = 0.0;
float h(float x) { return fract(sin(x * 91.17) * 43758.5); }
float r1(float a, float n) { float x = a * n; float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h(mod(i, n)), h(mod(i + 1.0, n)), f); }
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x) / TAU + 0.5;
	float k = r1(fract(a + t * 0.012), 34.0) * 0.6 + r1(fract(a - t * 0.019), 21.0) * 0.7;
	k = pow(smoothstep(0.52, 1.25, k), 1.6);
	float cae = pow(max(1.0 - r, 0.0), 1.7);
	vec3 o = mix(color2.rgb, color.rgb, smoothstep(0.1, 0.7, r)) * k * cae * 1.5 * haces;
	o += color.rgb * (exp(-r * r * 9.0) * 0.75 + cae * 0.10) * nucleo;
	if (onda >= 0.0) {
		float ro = 0.12 + onda * 0.86;
		float an = 0.016 + 0.05 * onda;
		float w = exp(-pow((r - ro) / an, 2.0)) * smoothstep(ro + 0.02, ro - 0.1, r) + 1.6 * exp(-pow((r - ro) / 0.006, 2.0));
		o += mix(vec3(1.0), color.rgb, 0.5) * w * pow(1.0 - onda, 1.4) * 1.3;
		o += color.rgb * smoothstep(ro, ro - 0.35, r) * step(r, ro) * pow(1.0 - onda, 2.0) * 0.35;
	}
	COLOR = vec4(o * COLOR.a * smoothstep(1.0, 0.85, r), 1.0);
}
