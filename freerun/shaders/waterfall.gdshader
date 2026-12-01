shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded;
// Cortina de agua de una cascada: franjas que caen, bordes deshilachados y espuma blanca abajo.

uniform vec4 water_color : source_color = vec4(0.78, 0.9, 0.95, 1.0);
uniform float speed = 1.6;

float h1(float x) { return fract(sin(x * 127.1) * 43758.5453); }

void fragment() {
	vec2 uv = UV;
	float col = floor(uv.x * 40.0);
	float sp = speed * (0.8 + 0.5 * h1(col));
	float streak = fract(uv.y * 3.0 - TIME * sp + h1(col + 3.0));
	float s = smoothstep(0.0, 0.25, streak) * (1.0 - smoothstep(0.55, 1.0, streak));
	float edge = smoothstep(0.0, 0.08, uv.x) * smoothstep(1.0, 0.92, uv.x);
	float foam = smoothstep(0.75, 1.0, uv.y);
	ALBEDO = mix(water_color.rgb, vec3(1.0), s * 0.35 + foam * 0.6);
	ALPHA = clamp((0.45 + s * 0.35 + foam * 0.3) * edge, 0.0, 0.95);
}
