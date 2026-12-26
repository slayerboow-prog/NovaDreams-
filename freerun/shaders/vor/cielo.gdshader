shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
// Espacio profundo: nebulosas, dos capas de estrellas y la curvatura que provoca VOR a su alrededor.
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 hacia = vec3(0.0, 0.3, -1.0);   // dirección de VOR
uniform float curva = 0.12;
uniform float reloj = 0.0;
varying vec3 d;
void vertex() { d = VERTEX; vec4 c = VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * VERTEX + CAMERA_POSITION_WORLD, 1.0); POSITION = PROJECTION_MATRIX * c; }
float estrellas(vec3 v, float n, float corte, float tam) {
	vec3 a = abs(v); vec2 q; float cara;
	if (a.x > a.y && a.x > a.z) { q = v.yz / a.x; cara = v.x > 0.0 ? 1.0 : 2.0; } else if (a.y > a.z) { q = v.xz / a.y; cara = v.y > 0.0 ? 3.0 : 4.0; } else { q = v.xy / a.z; cara = v.z > 0.0 ? 5.0 : 6.0; }
	q *= n; vec2 i = floor(q); float h = fract(sin(dot(vec3(i, cara), vec3(12.989, 78.233, 37.719))) * 43758.545);
	vec2 o = vec2(fract(h * 157.31), fract(h * 911.7)) * 0.7 - 0.35; float r = length(fract(q) - 0.5 - o);
	float px = fwidth(q.x) + fwidth(q.y); px = min(px, 0.35); float w = max(tam, px * 0.6);
	return step(corte, h) * exp(-r * r / (w * w)) * (tam * tam) / (w * w) * (0.4 + 0.6 * fract(h * 77.0)) * (0.8 + 0.2 * sin(reloj * 1.7 + h * 700.0));
}
void fragment() {
	vec3 v = normalize(d); vec3 h = normalize(hacia); float ang = acos(clamp(dot(v, h), -1.0, 1.0));
	vec3 eje = normalize(cross(h, v) + 1e-5); vec3 rad = cross(eje, h);
	float na = ang + curva * exp(-ang * 2.2) * sin(ang * 13.0 - reloj * 0.6) + curva * 0.35 * exp(-ang * ang * 3.0);
	v = h * cos(na) + rad * sin(na);
	vec2 uv = vec2(atan(v.x, -v.z) / 6.283185 + 0.5, acos(clamp(v.y, -1.0, 1.0)) / 3.141593);
	vec3 c = textureLod(panorama, uv, 0.0).rgb; c = mix(vec3(dot(c, vec3(0.3, 0.4, 0.3))), c, 0.85) * 0.95;
	// el polvo que lo rodea se enciende con su luz
	c += vec3(1.0, 0.60, 0.27) * exp(-ang * 2.1) * (0.10 + 0.95 * dot(c, vec3(0.45, 0.35, 0.2)));
	c += vec3(0.85, 0.9, 1.0) * estrellas(v, 130.0, 0.70, 0.050) * 1.3 + vec3(1.0, 0.85, 0.65) * estrellas(v.zxy, 34.0, 0.955, 0.024) * 3.0;
	c += vec3(1.0, 0.74, 0.42) * estrellas(v.yzx, 210.0, 0.45, 0.06) * smoothstep(0.03, 0.22, dot(c, vec3(0.4))) * 0.8;   // las nebulosas llevan polvo de estrellas
	ALBEDO = c;
}
