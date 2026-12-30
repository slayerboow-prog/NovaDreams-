shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// Horizonte real (Collserola, Montjuïc, el mar): color de la capa fundido con el aire
uniform vec3 aire : source_color = vec3(0.74, 0.76, 0.80);
uniform float luz = 1.0; uniform float mar = 0.0;
varying vec3 co; varying vec3 wp; varying vec3 wn;
void vertex() { co = COLOR.rgb; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() { float n = fract(sin(dot(floor(vec2(atan(wp.x, wp.z) * 420.0, wp.y * 2.2)), vec2(12.9, 78.2))) * 43758.5); vec3 c = pow(max(co, vec3(0.0)), vec3(2.0)) * (0.88 + 0.16 * n) * (0.72 + 0.38 * clamp(dot(wn, normalize(vec3(0.6, 0.4, -0.7))), 0.0, 1.0));
	float h = clamp((wp.y - 2.0) / 34.0, 0.0, 1.0); c = mix(c, mix(vec3(0.07, 0.15, 0.24), aire * 0.85, smoothstep(-4.0, 7.0, wp.y)) + 0.05 * step(0.93, n), mar); ALBEDO = mix(aire, c, mix(0.38, 0.62, h) * (1.0 - 0.35 * mar) + 0.35 * mar) * luz; }
