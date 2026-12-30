shader_type canvas_item;
render_mode unshaded, blend_disabled;
// ACABADO: nitidez que se adapta al contraste (como CAS: cinco lecturas) y etalonado de cine, todo en una pasada.
// El desenfoque de velocidad va aquí dentro: así la pantalla se copia y se recorre una sola vez por imagen (antes, dos al correr).
uniform sampler2D pantalla : hint_screen_texture, repeat_disable, filter_nearest;
uniform float nitidez = 0.40;            // 0 nada … 1 máxima
uniform float curva = 0.35;              // contraste en S: negros más hondos sin quemar las luces
uniform float vineta = 0.20;
uniform vec3 sombras = vec3(0.975, 0.995, 1.035);
uniform vec3 luces = vec3(1.02, 1.004, 0.975);
uniform float etalonado = 1.0;          // 0: solo el desenfoque (ajuste «acabado» apagado)
uniform float mov = 0.0;                // 0..1 desenfoque radial de velocidad en los bordes
uniform vec2 centro = vec2(0.5, 0.45);  // el atleta en la pantalla: a su alrededor queda nítido
uniform float aspecto = 1.78;
uniform float claro = 0.20;
uniform int muestras = 6;
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c;
	vec2 dc = SCREEN_UV - centro;
	float m = mov > 0.0 ? smoothstep(claro, claro + 0.45, length(vec2(dc.x * aspecto, dc.y))) * mov : 0.0;
	if (m >= 0.004) {
		// las lecturas se reparten a lo largo del radio con un desfase distinto en cada punto: sin él se ven imágenes dobles
		float n = float(muestras);
		vec2 q = fract(FRAGCOORD.xy * vec2(0.1031, 0.1030));
		q += dot(q, q.yx + 33.33);
		float ruido = fract((q.x + q.y) * q.x);      // sin dibujo reconocible: queda como grano fino
		vec2 paso = dc * 0.075 * m / n;
		c = vec3(0.0);
		for (int i = 0; i < muestras; i++) {
			c += textureLod(pantalla, SCREEN_UV - paso * (float(i) + ruido), 0.0).rgb;
		}
		c /= n;
	} else {
		vec3 e = textureLod(pantalla, SCREEN_UV, 0.0).rgb;
		c = e;
		if (etalonado > 0.5) {
			vec3 b = textureLod(pantalla, SCREEN_UV - vec2(0.0, px.y), 0.0).rgb;
			vec3 d = textureLod(pantalla, SCREEN_UV - vec2(px.x, 0.0), 0.0).rgb;
			vec3 f = textureLod(pantalla, SCREEN_UV + vec2(px.x, 0.0), 0.0).rgb;
			vec3 h = textureLod(pantalla, SCREEN_UV + vec2(0.0, px.y), 0.0).rgb;
			vec3 mn = min(e, min(min(b, d), min(f, h)));
			vec3 mx = max(e, max(max(b, d), max(f, h)));
			vec3 amp = sqrt(clamp(min(mn, 1.0 - mx) / max(mx, vec3(0.004)), 0.0, 1.0));      // donde ya hay mucho contraste no añade halos
			vec3 w = -amp * mix(0.0, 0.2, nitidez);
			c = clamp((e + (b + d + f + h) * w) / (1.0 + 4.0 * w), 0.0, 1.0);
		}
	}
	if (etalonado > 0.5) {
		c = mix(c, c * c * (3.0 - 2.0 * c), curva);
		float l = dot(c, vec3(0.299, 0.587, 0.114));
		c *= mix(sombras, luces, smoothstep(0.15, 0.75, l));
		vec2 v = (UV - 0.5) * vec2(1.15, 1.0);
		c *= 1.0 - vineta * smoothstep(0.18, 0.62, dot(v, v) * 1.35);
	}
	COLOR = vec4(c, 1.0);
}
