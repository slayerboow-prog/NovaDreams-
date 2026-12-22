shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Mar de nubes bajo las islas de ORIGINS (dos capas de ruido que se cruzan despacio)
uniform vec4 lit : source_color = vec4(1.0, 0.95, 0.88, 1.0);
uniform vec4 shade : source_color = vec4(0.62, 0.72, 0.86, 1.0);
varying vec3 wpos;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz * 0.012;
	float t = TIME * 0.006;
	float n = vn(p + t) * 0.5 + vn(p * 2.3 - t * 1.7) * 0.3 + vn(p * 5.1 + t * 2.0) * 0.2;
	float d = length(wpos.xz - CAMERA_POSITION_WORLD.xz);
	ALBEDO = mix(shade.rgb, lit.rgb, smoothstep(0.35, 0.7, n));
	ALPHA = smoothstep(0.22, 0.55, n + d * 0.0004) * (1.0 - smoothstep(700.0, 1250.0, d));
}
