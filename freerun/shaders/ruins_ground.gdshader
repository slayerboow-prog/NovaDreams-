shader_type spatial;
// Terreno de las Ruinas: arena y tierra en lo llano, hierba seca a manchas y roca estratificada en las
// paredes. El color del vértice (r) marca los caminos pisados.
uniform sampler2D t_sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float base_y = 0.0;
uniform float wet_y = -999.0;          // orilla del río cuando vuelve el agua
varying vec3 wpos;
varying vec3 wn;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}
void fragment() {
	float slope = 1.0 - normalize(wn).y;
	vec2 p = wpos.xz;
	float a = vn(p * 0.07);
	float b = vn(p * 0.6);
	vec3 sand = mix(texture(t_sand, p * 0.3).rgb, texture(t_sand, p.yx * 0.071).rgb, 0.4) * vec3(1.02, 0.86, 0.66);
	vec3 grass = texture(t_grass, p * 0.3).rgb * vec3(1.15, 1.05, 0.6);
	vec2 q = abs(wn.x) > abs(wn.z) ? wpos.zy : wpos.xy;
	vec3 rock = mix(texture(t_rock, q * 0.16).rgb, texture(t_rock, q * 0.05 + 0.4).rgb, 0.4);
	float band = vn(vec2(wpos.y * 1.1 + a * 3.0, 2.0));
	rock *= mix(vec3(0.92, 0.62, 0.42), vec3(1.2, 0.95, 0.7), band) * 1.15;
	float g = smoothstep(0.5, 0.68, a * 0.75 + b * 0.35) * (1.0 - COLOR.r);
	vec3 c = mix(sand, grass, g * 0.85);
	c = mix(c, sand * vec3(0.86, 0.78, 0.7), COLOR.r * 0.6);
	c = mix(c, rock, smoothstep(0.12, 0.32, slope + (b - 0.5) * 0.12));
	float h = wpos.y - base_y;
	c *= mix(0.62, 1.0, smoothstep(-13.0, -2.0, h));
	float wet = 1.0 - smoothstep(wet_y, wet_y + 0.9, h);
	c *= 1.0 - wet * 0.45;
	ALBEDO = c;
	ROUGHNESS = mix(0.96, 0.4, wet);
	SPECULAR = 0.25;
}
