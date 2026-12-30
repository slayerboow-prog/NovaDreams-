shader_type spatial;
// Suelo hidráulico de un piso del Eixample: baldosas de 20 cm con su dibujo, gastadas por donde se pisa
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz / 0.2; vec2 t = fract(p) - 0.5; vec2 a = abs(t);
	float dm = a.x + a.y; float d = max(a.x, a.y);
	float w = fwidth(p.x) * 1.5 + 0.004;
	vec3 c = vec3(0.80, 0.74, 0.60);
	c = mix(c, vec3(0.50, 0.20, 0.13), smoothstep(0.40 + w, 0.40 - w, dm));
	c = mix(c, vec3(0.80, 0.74, 0.60), smoothstep(0.30 + w, 0.30 - w, dm));
	c = mix(c, vec3(0.10, 0.30, 0.30), smoothstep(0.17 + w, 0.17 - w, d));
	c = mix(c, vec3(0.86, 0.70, 0.36), smoothstep(0.08 + w, 0.08 - w, dm));
	c = mix(c, vec3(0.08, 0.22, 0.20), smoothstep(0.21 + w, 0.21 - w, length(a - 0.5)));
	c = mix(c, vec3(0.14, 0.12, 0.10), smoothstep(0.492 - w, 0.5, d));
	float g = texture(ruido, wp.xz * 0.13).r; float g2 = texture(ruido, wp.xz * 0.9).g;
	c *= 0.62 + 0.5 * g;
	c = mix(c, vec3(dot(c, vec3(0.33))), smoothstep(0.55, 0.9, g2) * 0.35);
	ALBEDO = c * c;
	ROUGHNESS = 0.32 + 0.4 * g2;
	SPECULAR = 0.5;
}
