shader_type spatial;
render_mode cull_disabled;
// Barandilla de hierro de balcón del Eixample: barrotes, dos pasamanos y una fila de volutas, recortados sobre un solo plano
uniform vec2 suave = vec2(14.0, 60.0);
varying vec3 wp; varying vec3 wn; varying float d;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); d = distance(wp, CAMERA_POSITION_WORLD); }
void fragment() {
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.0), wn)); float x = dot(wp, t), y = 1.0 - UV.y;
	float px = max(fwidth(x), 0.0005); float gx = abs(fract(x / 0.115) - 0.5) * 0.115; float k = step(gx, 0.011 + px * 0.35);
	k = max(k, step(abs(y - 0.03), 0.022)); k = max(k, step(abs(y - 0.72), 0.016)); k = max(k, step(0.965, y));
	vec2 v = vec2(fract(x / 0.23) - 0.5, (y - 0.845) * 4.1) * 0.23; float r = length(v), a = atan(v.y, v.x); k = max(k, step(abs(fract(r * 15.0 - a * 0.1592) - 0.5), 0.17) * step(r, 0.098) * step(0.72, y));
	float tr = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))); float lejos = smoothstep(suave.x, suave.y, d); k = mix(k, step(tr, 0.34), lejos);      // de lejos, los barrotes no caben en un píxel: trama
	if (k < 0.5) discard;
	ALBEDO = COLOR.rgb * 0.5; ROUGHNESS = 0.55; METALLIC = 0.3; if (!FRONT_FACING) NORMAL = -NORMAL;
}
