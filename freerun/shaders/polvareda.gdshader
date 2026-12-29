shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Polvo en suspensión: bocanada blanda con volumen (luz del sol por arriba, sombra propia abajo) que gira, crece y se hace transparente.
// INSTANCE_CUSTOM: x azar, y edad 0..1, z opacidad.
uniform vec3 suelo : source_color = vec3(0.6, 0.595, 0.585);
uniform vec3 tinte : source_color = vec3(0.2, 0.55, 1.0);
uniform float luz = 0.0;
varying vec3 k;
void vertex() {
	k = INSTANCE_CUSTOM.xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
float az(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ru(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(az(i), az(i + vec2(1, 0)), f.x), mix(az(i + vec2(0, 1)), az(i + vec2(1, 1)), f.x), f.y); }
float hondo(vec2 p, float g) { return ru(p * 1.7 + g) * 0.50 + ru(p * 3.7 - g) * 0.27 + ru(p * 8.1 + g * 1.7) * 0.15 + ru(p * 17.0 - g * 0.6) * 0.08; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float g = k.x * 40.0, an = (k.x - 0.5) * 1.6 * k.y;
	vec2 q = mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an))) * p;
	q += (vec2(ru(q * 2.0 + g), ru(q * 2.0 - g)) - 0.5) * 0.55;                  // remolinos
	float n = hondo(q, g);
	float r = length(p);
	float d = clamp((1.0 - r) * 1.5, 0.0, 1.0) * smoothstep(0.24 + 0.30 * k.y, 0.80, n + (1.0 - r) * 0.42);
	float n2 = hondo(q + vec2(0.16, -0.26), g);                                  // un paso hacia el sol: si allí hay menos polvo, le da la luz
	float sol = clamp(0.50 + (n - n2) * 2.4 - p.y * 0.42, 0.0, 1.0);
	vec3 c = mix(suelo * vec3(0.40, 0.40, 0.45), suelo * vec3(1.10, 1.02, 0.92), sol);
	c += tinte * luz * (1.0 - k.y) * (1.0 - d) * 0.45;
	ALBEDO = c;
	ALPHA = d * k.z * (1.0 - k.y) * (1.0 - k.y * 0.4);
	ALPHA *= smoothstep(1.0, 3.4, -VERTEX.z);                                    // delante del objetivo no tapa al atleta
}
