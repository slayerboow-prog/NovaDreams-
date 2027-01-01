shader_type spatial;
// Hilos de energía sueltos, por fuera del cuerpo: una copia de la figura hinchada y revuelta de la que solo se ven las líneas.
// Con dos o tres capas a distinta altura se lee como una maraña de luz con fondo, no como un dibujo en la piel.
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fuerza = 0.0;
uniform float oscura = 0.0;
uniform float nova = 0.0;
uniform float alto = 0.03;
uniform float capa = 0.0;
uniform float suelo_y = -99.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec4 c4;
varying vec3 w;
varying float pies;
void vertex() {
	c4 = CUSTOM0;
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 nw = normalize(mat3(MODEL_MATRIX) * NORMAL);
	float n = textureLod(ruido, vec2(p.x + p.z + capa, p.y * 0.55) * 0.9 + vec2(0.0, -TIME * 0.22), 2.0).r;
	float n2 = textureLod(ruido, vec2(p.x - p.z, p.y * 0.8 + capa) * 2.1 + vec2(TIME * 0.10, -TIME * 0.35), 2.0).r;
	pies = smoothstep(0.75, 0.05, p.y - suelo_y);
	float h = alto * (0.15 + 2.0 * smoothstep(0.34, 0.72, n)) * (0.5 + n2) * (1.0 + 0.5 * pies) * (1.0 - 0.45 * COLOR.b);
	p += nw * h + vec3(0.0, 1.0, 0.0) * h * 0.8 * (1.0 - pies);
	w = p;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
float hilo(float f, float n, float fase, float ancho, float pix) {
	float x = f * n + fase, fw = max(fwidth(x), 1e-4);
	float d = abs(fract(x) - 0.5) / fw, a = max(ancho / pix, 0.75);
	return exp(-d * d / (a * a)) * smoothstep(0.60, 0.20, fw);
}
void fragment() {
	if (c4.w > 5.0) discard;                                   // el casco de la súper nova va limpio: ni hilos ni llamas encima

	float pix = length(dFdx(w)) * 0.7 + length(dFdy(w)) * 0.7;
	float n1 = texture(ruido, vec2(w.x + w.z, w.y * 0.7) * 1.3 + vec2(capa, -TIME * 0.25)).r, n2 = texture(ruido, vec2(w.x - w.z, w.y) * 2.6 + vec2(-capa, -TIME * 0.4)).r;
	vec4 c = c4 + (vec4(n1, n2, n2, n1) - 0.5) * vec4(0.55, 0.50, 0.30, 0.60);
	float v1 = smoothstep(0.42, 0.66, texture(ruido, c4.zy * 0.20 + COLOR.r * 0.5 + capa + TIME * 0.03).r), v2 = smoothstep(0.45, 0.68, texture(ruido, c4.xw * 0.22 - COLOR.r * 0.6 - capa + TIME * 0.04).r);
	float a = hilo(c.x, 2.1, capa + TIME * 0.09, 0.0016, pix) * v1 + hilo(c.w, 1.8, capa * 2.0 - TIME * 0.07, 0.0016, pix) * v2 + 0.65 * hilo(c.y, 3.4, capa + TIME * 0.11, 0.0010, pix) * v2 + 0.5 * hilo(c.z, 3.0, -TIME * 0.1, 0.0010, pix) * v1;
	float b = exp(-abs(fract(c.x * 2.1 + capa + TIME * 0.09) - 0.5) * 11.0) * v1 + exp(-abs(fract(c.w * 1.8 + capa * 2.0 - TIME * 0.07) - 0.5) * 11.0) * v2;
	vec3 c1 = mix(vec3(0.80, 0.31, 0.030), vec3(0.42, 0.06, 1.0), oscura), c2 = mix(vec3(1.0, 0.60, 0.19), vec3(0.80, 0.46, 1.0), oscura);
	float vi = nova * smoothstep(0.50, 0.60, n1);
	c1 = mix(c1, vec3(0.42, 0.06, 1.0), vi); c2 = mix(c2, vec3(0.80, 0.46, 1.0), vi);
	float late = 0.55 + 0.9 * smoothstep(0.4, 0.7, n2);
	ALBEDO = (c2 * a * 1.15 + c1 * b * 0.20) * late * fuerza * (1.0 - 0.45 * pies) * smoothstep(0.0, 0.03, w.y - suelo_y);
	ALPHA = 1.0;
}
