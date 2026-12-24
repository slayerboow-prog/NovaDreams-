shader_type canvas_item;
render_mode blend_premul_alpha;
// Placa de cristal azul marino con marco de metal: esquinas recortadas, bisel, filete interior,
// líneas técnicas, reflejo diagonal y barrido de luz. Todo sale de una distancia: nítido a cualquier tamaño.
uniform vec2 tam = vec2(300.0, 80.0);
uniform float margen = 28.0;
uniform vec4 corte = vec4(16.0, 4.0, 16.0, 4.0);      // sup-izq, sup-der, inf-der, inf-izq
uniform vec4 fondo_a : source_color = vec4(0.063, 0.149, 0.29, 0.93);
uniform vec4 fondo_b : source_color = vec4(0.027, 0.075, 0.161, 0.95);
uniform vec4 acento : source_color = vec4(0.125, 0.749, 1.0, 1.0);
uniform float franja = 0.0;                            // canto de color a la izquierda (px)
uniform float filete = 1.0;
uniform float tecnica = 1.0;                           // tramado y líneas técnicas
uniform float halo = 0.35;
uniform float abre = 1.0;                              // 0..1 se despliega en diagonal
uniform float desde = 0.0;                             // 0 izquierda · 0.5 centro
uniform float barrido = -1.0;                          // 0..1 pasa el destello
uniform float opaco = 1.0;
varying vec2 p;
void vertex() { p = UV * (tam + margen * 2.0) - margen; }
float dist(vec2 q) {
	vec2 h = tam * 0.5;
	vec2 c = q - h;
	vec2 a = abs(c) - h;
	float d = max(a.x, a.y);
	float k = c.x < 0.0 ? (c.y < 0.0 ? corte.x : corte.w) : (c.y < 0.0 ? corte.y : corte.z);
	return max(d, (a.x + a.y + k) * 0.70711);
}
float az(vec2 v) { return fract(sin(dot(v, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float d = dist(p);
	float px = max(fwidth(p.y), 0.001);
	vec2 g = vec2(dist(p + vec2(1.0, 0.0)) - dist(p - vec2(1.0, 0.0)), dist(p + vec2(0.0, 1.0)) - dist(p - vec2(0.0, 1.0)));
	g /= max(length(g), 0.001);
	float luz = dot(g, normalize(vec2(-0.45, -0.9)));
	vec2 u = p / tam;
	// interior
	vec4 f = mix(fondo_a, fondo_b, smoothstep(0.0, 1.0, u.y * 0.8 + u.x * 0.25));
	float cepillo = az(vec2(floor(p.y * 1.5), 3.0)) * 0.5 + az(vec2(floor(p.x * 0.05) , floor(p.y * 1.5))) * 0.5;
	f.rgb += (cepillo - 0.5) * 0.016;
	float dg = p.x + p.y * 0.55;
	f.rgb += acento.rgb * 0.055 * smoothstep(tam.x * 0.30, tam.x * 0.30 + 1.5, dg) * (1.0 - smoothstep(tam.x * 0.62, tam.x * 0.62 + 1.5, dg)) * (1.0 - u.y);
	float tr = smoothstep(0.45, 0.55, abs(fract((p.x + p.y) / 9.0) - 0.5) * 2.0);
	f.rgb += acento.rgb * tr * 0.10 * tecnica * smoothstep(0.62, 1.0, u.x) * smoothstep(0.3, 1.0, u.y);
	f.rgb += acento.rgb * 0.16 * exp(-max(-d - 5.0, 0.0) / 9.0) * filete;                 // luz que entra por el filete
	// canto de color
	if (franja > 0.0) {
		float fr = 1.0 - smoothstep(franja - px, franja + px, p.x - 4.0 + (p.y - tam.y * 0.5) * 0.0);
		vec3 cf = acento.rgb * (0.78 + 0.35 * (1.0 - u.y)) + 0.25 * smoothstep(2.0, 0.0, abs(p.x - 5.0));
		f = mix(f, vec4(cf, 1.0), fr);
	}
	// marco de metal: 3 px con bisel
	float marco = smoothstep(-3.4 - px, -3.4, d);
	vec3 acero = mix(vec3(0.20, 0.27, 0.40), vec3(0.80, 0.87, 0.97), smoothstep(-0.35, 1.0, luz));
	acero = mix(acero, acero * (0.8 + 0.5 * cepillo), 0.5);
	acero = mix(acero, acento.rgb * (0.55 + 0.6 * smoothstep(-0.6, 1.0, luz)), 0.42);
	float hueco = smoothstep(-5.0 - px, -5.0, d) * (1.0 - marco);
	float fil = (1.0 - smoothstep(0.55, 0.55 + px, abs(d + 6.6))) * filete;
	f.rgb = mix(f.rgb, acento.rgb, fil * 0.62); f.a = mix(f.a, 1.0, fil * 0.6);
	f = mix(f, vec4(0.012, 0.035, 0.08, 1.0), hueco);
	f = mix(f, vec4(acero, 1.0), marco);
	// barrido
	float b = (dg - mix(-0.25, 1.35, barrido) * (tam.x + tam.y * 0.5)) / max(tam.x * 0.10, 24.0);
	float br = exp(-b * b * 2.2) + 0.55 * exp(-pow(b + 1.7, 2.0) * 22.0);
	f.rgb += mix(acento.rgb, vec3(1.0), 0.55) * br * (0.42 + marco * 0.9) * step(0.0, barrido);
	float den = 1.0 - smoothstep(-px * 0.5, px * 0.5, d);
	// sombra y halo por fuera
	float ds = dist(p - vec2(0.0, 7.0));
	float so = 0.62 * smoothstep(20.0, -6.0, ds);
	float ha = halo * exp(-max(d, 0.0) / 6.5) * smoothstep(margen * 0.98, margen * 0.4, d);
	vec4 o = vec4(acento.rgb * ha * (1.0 - den), so * (1.0 - den));
	o = mix(o, vec4(f.rgb * f.a, f.a), den);
	// se despliega cortando en diagonal, con un filo encendido
	float t = (p.x - (tam.y - p.y) * 0.35) / tam.x;
	float w = abs(t - desde) / max(desde, 1.0 - desde);
	float lim = mix(-0.12, 1.45, abre);
	float m = 1.0 - smoothstep(lim - 0.012, lim, w);
	float filo = exp(-abs(w - lim) * 26.0) * den * step(abre, 0.999);
	o *= m;
	o.rgb += mix(acento.rgb, vec3(1.0), 0.6) * filo * 0.9;
	COLOR = o * opaco * COLOR.a;
}
