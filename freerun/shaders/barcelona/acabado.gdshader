shader_type canvas_item;
// Acabado de imagen del mapa de Barcelona (solo el 3D: va por debajo de la interfaz)
uniform sampler2D pantalla : hint_screen_texture, filter_linear, repeat_disable;
uniform float nitidez = 0.55;
uniform float vineta = 0.17;
uniform float grano = 0.018;
uniform float contraste = 0.22;
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE; vec3 c = texture(pantalla, SCREEN_UV).rgb;
	if (nitidez > 0.0) {
		vec3 b = texture(pantalla, SCREEN_UV + vec2(px.x, 0.0)).rgb + texture(pantalla, SCREEN_UV - vec2(px.x, 0.0)).rgb + texture(pantalla, SCREEN_UV + vec2(0.0, px.y)).rgb + texture(pantalla, SCREEN_UV - vec2(0.0, px.y)).rgb;
		c = max(c + (c - b * 0.25) * nitidez, vec3(0.0));
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c *= mix(vec3(0.97, 0.99, 1.035), vec3(1.04, 1.0, 0.95), smoothstep(0.08, 0.75, l));      // sombras frías, luces cálidas
	c = mix(c, c * c * (3.0 - 2.0 * c), contraste);                                                  // un poco más de contraste en los medios
	vec2 q = SCREEN_UV - 0.5; c *= 1.0 - vineta * pow(clamp(length(q) * 1.35, 0.0, 1.0), 2.6);
	c += (fract(sin(dot(FRAGCOORD.xy + fract(TIME) * 61.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * grano;
	COLOR = vec4(c, 1.0);
}
