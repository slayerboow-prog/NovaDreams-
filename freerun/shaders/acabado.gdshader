shader_type canvas_item;
render_mode unshaded, blend_disabled;
// ACABADO: nitidez que se adapta al contraste (como CAS: cinco lecturas) y etalonado de cine, todo en una pasada.
uniform sampler2D pantalla : hint_screen_texture, repeat_disable, filter_nearest;
uniform float nitidez = 0.40;            // 0 nada … 1 máxima
uniform float curva = 0.35;              // contraste en S: negros más hondos sin quemar las luces
uniform float vineta = 0.20;
uniform vec3 sombras = vec3(0.975, 0.995, 1.035);
uniform vec3 luces = vec3(1.02, 1.004, 0.975);
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 e = textureLod(pantalla, SCREEN_UV, 0.0).rgb;
	vec3 b = textureLod(pantalla, SCREEN_UV - vec2(0.0, px.y), 0.0).rgb;
	vec3 d = textureLod(pantalla, SCREEN_UV - vec2(px.x, 0.0), 0.0).rgb;
	vec3 f = textureLod(pantalla, SCREEN_UV + vec2(px.x, 0.0), 0.0).rgb;
	vec3 h = textureLod(pantalla, SCREEN_UV + vec2(0.0, px.y), 0.0).rgb;
	vec3 mn = min(e, min(min(b, d), min(f, h)));
	vec3 mx = max(e, max(max(b, d), max(f, h)));
	vec3 amp = sqrt(clamp(min(mn, 1.0 - mx) / max(mx, vec3(0.004)), 0.0, 1.0));      // donde ya hay mucho contraste no añade halos
	vec3 w = -amp * mix(0.0, 0.2, nitidez);
	vec3 c = clamp((e + (b + d + f + h) * w) / (1.0 + 4.0 * w), 0.0, 1.0);
	c = mix(c, c * c * (3.0 - 2.0 * c), curva);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c *= mix(sombras, luces, smoothstep(0.15, 0.75, l));
	vec2 v = (UV - 0.5) * vec2(1.15, 1.0);
	c *= 1.0 - vineta * smoothstep(0.18, 0.62, dot(v, v) * 1.35);
	COLOR = vec4(c, 1.0);
}
