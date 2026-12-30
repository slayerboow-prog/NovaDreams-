shader_type spatial;
render_mode unshaded, cull_disabled;
// Agua del subsuelo (quieta) y de los toboganes (corre a lo largo de UV.y)
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float corre = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (corre > 0.5) { vec2 u = vec2(UV.x * 0.8, UV.y - TIME * 1.1); float a = texture(ruido, u * vec2(1.0, 0.35)).r; float b = texture(ruido, u * vec2(2.3, 0.6) + 0.37).g; float e = smoothstep(0.52, 0.80, a * 0.6 + b * 0.5); float bor = smoothstep(0.36, 0.5, abs(UV.x - 0.5));
		ALBEDO = mix(vec3(0.03, 0.30, 0.42), vec3(0.75, 0.93, 0.96), clamp(e + bor * 0.5, 0.0, 1.0)); if (COLOR.r < 0.7) { ALBEDO = mix(vec3(0.02, 0.13, 0.14), vec3(0.34, 0.52, 0.48), clamp(e * 0.8 + bor * 0.35, 0.0, 1.0)); } }
	else { float a = texture(ruido, wp.xz * 0.11 + vec2(TIME * 0.012, 0.0)).r; float b = texture(ruido, wp.zx * 0.23 - vec2(0.0, TIME * 0.02)).g; ALBEDO = mix(vec3(0.010, 0.030, 0.026), vec3(0.10, 0.20, 0.16), smoothstep(0.55, 0.85, a * 0.6 + b * 0.5)) * COLOR.rgb * 2.0 + vec3(0.004, 0.010, 0.009); }
}
