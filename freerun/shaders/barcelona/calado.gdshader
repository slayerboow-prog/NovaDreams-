shader_type spatial;
render_mode cull_disabled;
// Aguja calada de la Catedral: tracería abierta en cada plemento
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() { vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), wn)); vec2 p = vec2(dot(wp, t), wp.y); vec2 g = p / vec2(1.15, 1.7); g.x += 0.5 * mod(floor(g.y), 2.0); vec2 f = (fract(g) - 0.5) * vec2(1.15, 1.7);
	float a = length(vec2(abs(f.x) + 0.16, f.y)) - 0.50; float cu = min(min(length(f - vec2(0.0, 0.62)), length(f - vec2(0.0, -0.62))), 9.0) - 0.13; if (min(a, cu) < 0.0) { discard; }
	float b = smoothstep(0.0, 0.10, min(a, cu)); if (!FRONT_FACING) { NORMAL = -NORMAL; } vec3 c = vec3(0.30, 0.245, 0.175) * (0.6 + 0.4 * b); ALBEDO = FRONT_FACING ? c : c * 0.4; ROUGHNESS = 0.9; }
