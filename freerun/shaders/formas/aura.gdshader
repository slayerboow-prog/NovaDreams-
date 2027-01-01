shader_type spatial;
// Neblina de energía detrás del cuerpo: recorta la silueta. Va siempre por detrás (se aleja de la cámara), así nunca lo tapa.
// Ancestral: luz. Oscura: nebulosa espesa, con grumos negros y el filo violeta.
render_mode unshaded, fog_disabled, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fuerza = 0.0;
uniform float oscura = 0.0;
uniform float dominado = 0.0;
uniform float nova = 0.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
void vertex() {
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	c.xyz *= 1.0 + 0.55 / max(length(c.xyz), 0.5);
	c.xy += (UV - 0.5) * vec2(1.0, -1.0) * mix(3.6, 4.6, dominado);
	POSITION = PROJECTION_MATRIX * c;
}
float fb(vec2 p) { return texture(ruido, p).r * 0.54 + texture(ruido, p * 2.13 + 0.31).r * 0.28 + texture(ruido, p * 4.7 + 0.73).r * 0.18; }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p * vec2(1.25, 0.92));
	float t = TIME;
	float w = fb(p * 0.30 + vec2(0.0, t * 0.05));
	float n = fb(p * 0.52 + vec2(w * 0.42, t * 0.10 + w * 0.25));
	float n2 = fb(p * 1.25 + vec2(-w * 0.35, t * 0.16) + n * 0.12);
	float nube = smoothstep(0.36, 0.70, n * 0.62 + n2 * 0.38);
	float cae = pow(max(1.0 - r, 0.0), 1.6);
	float hebra = exp(-pow(abs(n - 0.5) * 40.0, 2.0)) * smoothstep(0.42, 0.62, n2);
	vec3 a = vec3(0.80, 0.34, 0.055) * cae * (0.14 + 0.34 * nube) + vec3(0.95, 0.52, 0.16) * hebra * cae * 0.28;
	// oscura: grumos negros delante de una nube violeta, con el borde encendido
	float silueta = pow(max(1.0 - length(p * vec2(2.5, 1.12) + vec2(0.0, 0.04)), 0.0), 0.55);
	float gr = n2 * 0.66 + n * 0.34, grumo = smoothstep(0.50, 0.56, gr), filo = exp(-pow((gr - 0.495) * 42.0, 2.0));
	vec2 gp = (p + vec2(0.0, -t * 0.03)) * 70.0, gc = floor(gp), gf = fract(gp) - 0.5; float gh = fract(sin(dot(gc, vec2(12.98, 78.23))) * 43758.5);
	float brasa = exp(-dot(gf, gf) * 45.0) * step(0.93, gh) * 2.4 * (0.5 + 0.5 * sin(t * 4.0 + gh * 400.0));
	vec3 o = vec3(0.20, 0.030, 0.62) * (silueta * 0.95 * (0.25 + nube) + cae * 0.22 * nube) + vec3(0.58, 0.20, 1.0) * filo * silueta * 0.85 + vec3(0.70, 0.40, 1.0) * brasa * silueta * 0.9;
	o *= 1.0 - 0.90 * grumo;
	float f = fuerza * mix(mix(1.25, 0.70, oscura), mix(2.1, 1.25, oscura), dominado);
	float h2 = exp(-pow(abs(n2 - 0.5) * 34.0, 2.0)) * smoothstep(0.40, 0.66, n) * cae;
	vec3 sn = mix(vec3(0.62, 0.23, 0.035), vec3(0.17, 0.050, 0.40), smoothstep(0.38, 0.64, w + p.x * 0.16)) * (cae * (0.08 + 0.16 * nube) + silueta * 0.20) + mix(vec3(1.0, 0.62, 0.26), vec3(0.62, 0.32, 1.0), smoothstep(0.38, 0.64, w + p.x * 0.16)) * (hebra * cae * 0.16 + h2 * 0.16 + brasa * silueta * 0.5);
	a = mix(a, sn, nova);
	ALBEDO = mix(a, o, oscura) * f;
	ALPHA = oscura * clamp(grumo * silueta * 1.5, 0.0, 0.88) * clamp(fuerza, 0.0, 1.0);
}
