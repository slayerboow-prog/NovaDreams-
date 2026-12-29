shader_type spatial;
#include "res://shaders/grietas.gdshaderinc"
// Materiales del mundo de PROFECT FREERUNN, procedurales y baratos (sin texturas: perfecto para
// móvil y web). Coordenadas de mundo con proyección triplanar simple. Patrones:
//   0 pintura/estuco · 1 hormigón (juntas de panel) · 2 asfalto · 3 roca caliza (estratos)
//   4 arena · 5 ladrillo · 6 fachada de cristal con ventanas · 7 césped/hojas · 8 metal
//   9 madera · 10 baldosa · 11 acento morado (brilla un poco)
//   12 fachada mediterránea: estuco con ventanas (cristal oscuro, marco claro, contraventanas de
//      color), zócalo más oscuro y cornisa por planta · 13 losas de plaza grandes (piedra clara)
//   19 cubierta de hormigón de la arena: losas de anchos variados, juntas de dilatación

uniform vec4 albedo : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform vec4 albedo2 : source_color = vec4(0.6, 0.6, 0.6, 1.0);
uniform int pattern = 0;
uniform float wind = 0.0;              // copas de árboles: vaivén con el viento (0 = quieto)
uniform float scale = 1.0;
uniform float roughness_value = 0.85;
uniform float metallic_value = 0.0;
uniform vec4 shutter : source_color = vec4(0.25, 0.42, 0.36, 1.0);   // contraventanas (patrón 12)

// Textura (assets/textures/world, ver tools/gen_world_textures.py): grano, poros, vetas, briznas.
// tex_mode 0 = sin textura · 1 = detalle (multiplica el color por su luminancia relativa)
// · 2 = color (césped: la textura manda y el color del material la tiñe). Dos escalas mezcladas
// y giradas para que no se note la repetición.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int tex_mode = 0;
uniform float tex_scale = 0.5;          // repeticiones por metro
uniform float tex_strength = 0.7;
uniform vec3 tex_avg = vec3(0.5);        // color medio de la textura
// 1 = textura pegada a la pieza (coordenadas locales): piezas que se mueven o giran
uniform float local_space = 0.0;
uniform float relieve = 0.022;           // m que separa lo más claro de lo más oscuro

varying vec3 wpos;
varying vec3 wnorm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.13 + 7.1) * 0.3 + vnoise(p * 4.7 + 3.3) * 0.15;
}

// Línea de rejilla antialiasada (distancia a la junta más cercana)
float joint(float x, float period, float width) {
	float d = abs(fract(x / period + 0.5) - 0.5) * period;
	float fw = max(fwidth(x), 0.0001);
	return 1.0 - smoothstep(width, width + fw * 1.5, d);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (local_space > 0.5) {
		wpos = VERTEX;
		wnorm = NORMAL;
	}
	if (wind > 0.0) {
		// Vaivén lento de toda la copa + rachas + temblor de hojas que cambia de un vértice a otro
		float ph = wpos.x * 0.21 + wpos.z * 0.17;
		float gust = 0.6 + 0.4 * sin(TIME * 0.37 + wpos.x * 0.013);
		vec2 sway = vec2(sin(TIME * 1.3 + ph), cos(TIME * 1.1 + ph * 1.3)) * 0.07 * gust;
		sway += vec2(sin(TIME * 6.1 + wpos.y * 3.0 + ph * 4.0), cos(TIME * 5.3 + wpos.y * 2.0)) * 0.018;
		VERTEX.xz += sway * wind;
	}
}

void fragment() {
	vec3 n = abs(wnorm);
	bool topf = wnorm.y > 0.6;
	vec2 uv = topf || wnorm.y < -0.6 ? wpos.xz : (n.x > n.z ? wpos.zy : wpos.xy);
	uv *= scale;
	vec3 c = albedo.rgb;
	float rough = roughness_value;
	float metal = metallic_value;
	vec3 emit = vec3(0.0);
	if (pattern == 0) {
		c = mix(albedo.rgb, albedo2.rgb, fbm(uv * 0.35) * 0.6);
		c *= 0.94 + 0.06 * vnoise(uv * 6.0);
		// pintura con uso: desconchones pequeños y polvo en las caras de arriba
		float chip = smoothstep(0.78, 0.84, fbm(uv * 3.1 + 2.0)) * smoothstep(0.4, 0.7, vnoise(uv * 17.0));
		c = mix(c, c * 0.55 + vec3(0.06), chip * 0.7);
		rough = mix(rough, 0.92, chip);
		if (topf) c = mix(c, c * vec3(0.93, 0.91, 0.88), fbm(uv * 0.9) * 0.35);
	} else if (pattern == 1) {
		c = mix(albedo.rgb, albedo2.rgb, fbm(uv * 0.5) * 0.7);
		c *= 0.92 + 0.08 * vnoise(uv * 9.0);
		float j = max(joint(uv.x, 1.5, 0.012), joint(uv.y, 1.5, 0.012));
		c *= 1.0 - j * 0.25;
	} else if (pattern == 2) {
		float s = vnoise(uv * 14.0);
		c = mix(albedo.rgb, albedo2.rgb, step(0.82, s) * 0.3 + fbm(uv * 0.3) * 0.3);
	} else if (pattern == 3) {
		// Caliza: estratos horizontales ondulados + manchas; las caras de arriba algo más claras
		float y = wpos.y + fbm(wpos.xz * 0.12) * 1.6;
		float strata = fbm(vec2(y * 1.7, (wpos.x + wpos.z) * 0.05));
		c = mix(albedo2.rgb, albedo.rgb, smoothstep(0.25, 0.8, strata));
		c *= 0.86 + 0.18 * fbm(uv * 1.3);
		float crack = 1.0 - smoothstep(0.0, 0.02, abs(fbm(uv * 1.6) - 0.5));
		c *= 1.0 - crack * 0.12;
		if (topf) c = mix(c, c * vec3(1.04, 1.03, 0.98), 0.6);
		// Línea de humedad cerca del mar
		c *= mix(0.72, 1.0, smoothstep(-0.6, 1.2, wpos.y));
	} else if (pattern == 4) {
		c = mix(albedo.rgb, albedo2.rgb, fbm(uv * 0.6) * 0.8);
		c *= 0.95 + 0.05 * vnoise(uv * 30.0);
		// Arena mojada junto al agua
		c *= mix(0.7, 1.0, smoothstep(-0.55, 0.15, wpos.y));
	} else if (pattern == 5) {
		vec2 b = uv * vec2(1.0 / 0.25, 1.0 / 0.08);
		b.x += step(1.0, mod(floor(b.y), 2.0)) * 0.5;
		float jb = max(joint(b.x * 0.25, 0.25, 0.006), joint(uv.y, 0.08, 0.005));
		c = mix(albedo.rgb, albedo2.rgb, hash21(floor(b)) * 0.7);
		c = mix(c, vec3(0.78, 0.76, 0.72), jb * 0.8);
	} else if (pattern == 6) {
		// Fachada: ventanas en las caras verticales (cristal oscuro reflectante, marcos)
		if (!topf && wnorm.y > -0.6) {
			vec2 w = vec2(uv.x / 1.8, uv.y / 3.0);
			vec2 f = fract(w);
			float win = step(0.12, f.x) * step(f.x, 0.88) * step(0.22, f.y) * step(f.y, 0.86);
			float lit = step(0.86, hash21(floor(w)));
			c = mix(albedo2.rgb, albedo.rgb, win);
			rough = mix(0.8, 0.08, win);
			metal = mix(0.0, metallic_value, win);
			emit = vec3(1.0, 0.86, 0.6) * win * lit * 0.06;
		} else {
			c = albedo2.rgb * 0.9;
			rough = 0.85; metal = 0.0;
		}
	} else if (pattern == 7) {
		c = mix(albedo.rgb, albedo2.rgb, fbm(uv * 0.4));
		c *= 0.88 + 0.16 * vnoise(uv * 8.0);
	} else if (pattern == 8) {
		float brushed = vnoise(vec2(uv.x * 0.6, uv.y * 30.0));
		c = albedo.rgb * (0.9 + 0.12 * brushed);
		float rust = smoothstep(0.62, 0.85, fbm(uv * 0.8));
		c = mix(c, albedo2.rgb, rust * 0.6);
		rough = mix(roughness_value, 0.9, rust);
		// arañazos finos (más brillantes y más pulidos) y manchas de grasa
		float scr = smoothstep(0.93, 0.99, vnoise(vec2(uv.x * 40.0 + uv.y * 7.0, uv.y * 2.0)));
		c = mix(c, c * 1.35 + vec3(0.04), scr * 0.5);
		rough = mix(rough, roughness_value * 0.5, scr);
		float grease = smoothstep(0.6, 0.9, fbm(uv * 2.3 + 5.0));
		c *= 1.0 - grease * 0.18;
	} else if (pattern == 9) {
		float plank = joint(uv.x, 0.18, 0.006);
		float pid = hash21(vec2(floor(uv.x / 0.18), 3.0));
		c = mix(albedo.rgb, albedo2.rgb, vnoise(vec2(uv.x * 6.0, uv.y * 0.6)) * 0.7);
		c *= 0.86 + 0.24 * pid;
		float grain = sin((uv.x + vnoise(vec2(uv.x * 3.0, uv.y * 0.8)) * 0.08) * 220.0);
		c *= 0.94 + 0.06 * grain;
		float knot = 1.0 - smoothstep(0.0, 0.05, length(fract(uv * vec2(5.5, 0.9) + pid) - 0.5) - 0.02);
		c *= 1.0 - knot * 0.35 * step(0.7, pid);
		c *= 1.0 - plank * 0.35;
		rough = mix(rough, rough + 0.1, pid);
	} else if (pattern == 10) {
		float j = max(joint(uv.x, 0.6, 0.008), joint(uv.y, 0.6, 0.008));
		c = mix(albedo.rgb, albedo2.rgb, hash21(floor(uv / 0.6)) * 0.35);
		c *= 1.0 - j * 0.3;
	} else if (pattern == 12) {
		c = mix(albedo.rgb, albedo2.rgb, fbm(uv * 0.35) * 0.55);
		c *= 0.95 + 0.05 * vnoise(uv * 7.0);
		if (!topf && wnorm.y > -0.6) {
			float hx = (n.x > n.z ? wpos.z : wpos.x);
			float yy = wpos.y;
			// Plantas de 3 m: ventana de 1,1 × 1,5 m centrada en cada hueco de 3,2 m
			float fx = fract(hx / 3.2);
			float fy = fract(yy / 3.0);
			float cell = hash21(floor(vec2(hx / 3.2, yy / 3.0)) + 7.0);
			float win = step(0.33, fx) * step(fx, 0.67) * step(0.3, fy) * step(fy, 0.8) * step(1.0, yy);
			float frame = step(0.3, fx) * step(fx, 0.7) * step(0.27, fy) * step(fy, 0.83) * step(1.0, yy) * (1.0 - win);
			// Contraventanas a los lados (algunas cerradas: tapan la ventana)
			float sh = (step(0.21, fx) * step(fx, 0.3) + step(0.7, fx) * step(fx, 0.79)) * step(0.3, fy) * step(fy, 0.8) * step(1.0, yy);
			float closed = step(0.78, cell);
			vec3 glass = mix(vec3(0.1, 0.12, 0.15), vec3(0.45, 0.55, 0.66), smoothstep(0.45, 0.8, fy));
			vec3 slats = shutter.rgb * (0.8 + 0.2 * step(0.5, fract(yy * 9.0)));
			c = mix(c, vec3(0.93, 0.92, 0.88), frame);
			c = mix(c, closed > 0.5 ? slats : glass, win);
			c = mix(c, slats, sh * (1.0 - closed));
			rough = mix(rough, 0.12, win * (1.0 - closed));
			emit = vec3(1.0, 0.85, 0.6) * win * (1.0 - closed) * step(0.93, cell) * 0.08;
			// Cornisa fina en cada forjado y zócalo oscuro a pie de calle
			float sd = abs(fract(yy / 3.0 + 0.5) - 0.5) * 3.0;
			float slab = 1.0 - smoothstep(0.04, 0.1, sd);
			c *= 1.0 - slab * 0.12 * step(1.0, yy);
			c = mix(c, albedo2.rgb * 0.7, (1.0 - step(0.75, yy)) * 0.8);
			// el hueco es hondo: el dintel y una jamba le echan sombra; el cristal devuelve el cielo al sesgo
			float hon = win * (1.0 - closed);
			c *= 1.0 - hon * 0.75 * max(smoothstep(0.70, 0.80, fy), smoothstep(0.37, 0.33, fx));
			c = mix(c, vec3(0.42, 0.46, 0.55), hon * 0.55 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0));
			// chorretones bajo los alféizares y la cornisa, y salpicadura de la calle
			float ch = vnoise(vec2(hx * 9.0, 1.5)) * vnoise(vec2(hx * 31.0, 4.0));
			float cae = smoothstep(0.0, 0.27, fy) * (1.0 - smoothstep(0.27, 0.29, fy)) * step(0.28, fx) * step(fx, 0.72);
			c *= 1.0 - 0.26 * smoothstep(0.08, 0.60, ch) * max(cae, smoothstep(0.55, 1.0, fy) * 0.6) * (1.0 - win) * (1.0 - frame);
			c *= 1.0 - 0.30 * (1.0 - smoothstep(0.0, 1.6, yy)) * (0.4 + 0.6 * fbm(vec2(hx * 1.7, yy * 2.0)));
		}
	} else if (pattern == 13) {
		vec2 q = uv / vec2(1.2, 0.8);
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		float j = max(joint(q.x * 1.2, 1.2, 0.01), joint(uv.y, 0.8, 0.008));
		float stn = hash21(floor(q));
		c = mix(albedo.rgb, albedo2.rgb, stn * 0.6 + fbm(uv * 0.8) * 0.3);
		c *= 0.93 + 0.07 * vnoise(uv * 12.0);
		c *= 1.0 - j * 0.35;
	} else if (pattern == 14) {
		// Rótulo de neón: tubos luminosos formando signos (rejilla de trazos aleatorios por celda)
		// sobre fondo oscuro, con un parpadeo leve de algunos rótulos
		vec2 g = uv * vec2(1.6, 1.6);
		vec2 cell = floor(g);
		vec2 f = fract(g);
		float h = hash21(cell + floor(wpos.xz * 0.05));
		float hb = step(0.32, h) * (1.0 - step(0.15, abs(f.y - (0.25 + 0.5 * step(0.6, h)))));
		float vb = step(0.55, fract(h * 7.3)) * (1.0 - step(0.12, abs(f.x - (0.3 + 0.4 * fract(h * 3.1)))));
		float tube = max(hb, vb);
		float flick = 0.82 + 0.18 * step(0.08, fract(sin(TIME * 7.0 + h * 40.0) * 43758.5));
		c = mix(vec3(0.02, 0.02, 0.03), albedo.rgb, tube);
		rough = 0.25;
		emit = albedo.rgb * tube * 3.2 * flick + albedo2.rgb * 0.06;
	} else if (pattern == 15) {
		// Hormigón brutalista encofrado con tablas: vetas horizontales de tabla, agujeros de los
		// latiguillos, manchas de agua que bajan desde arriba y zonas más oscuras de humedad
		c = mix(albedo.rgb, albedo2.rgb, fbm(uv * 0.45) * 0.75);
		float board = joint(wpos.y, 0.16, 0.006) * (topf ? 0.0 : 1.0);
		float grain = vnoise(vec2(uv.x * 2.5, wpos.y * 26.0));
		c *= (0.93 + 0.07 * grain) * (1.0 - board * 0.18);
		vec2 tie = abs(fract(uv / vec2(0.8, 0.64)) - 0.5);
		float hole = 1.0 - smoothstep(0.035, 0.05, length(tie * vec2(0.8, 0.64)));
		c *= 1.0 - hole * 0.45 * (topf ? 0.0 : 1.0);
		float streak = smoothstep(0.55, 0.9, vnoise(vec2((n.x > n.z ? wpos.z : wpos.x) * 3.0, 0.5))) * (topf ? 0.0 : 1.0);
		c *= 1.0 - streak * 0.22 * (0.6 + 0.4 * fbm(vec2(uv.x * 2.0, wpos.y * 0.3)));
		c *= mix(0.82, 1.0, smoothstep(0.0, 1.2, wpos.y));
		// Coronaciones y azoteas: hormigón envejecido más oscuro, con manchas de humedad y líquenes
		if (topf) {
			float wet = smoothstep(0.45, 0.75, fbm(uv * 0.35));
			c *= 0.74 * (0.88 + 0.24 * fbm(uv * 1.7));
			c = mix(c, c * vec3(0.78, 0.82, 0.74), wet * 0.6);
		}
	} else if (pattern == 16) {
		// Muro cortina de rascacielos: montantes verticales, franja opaca en cada forjado, cristal
		// que refleja el cielo (más claro arriba) y alguna oficina encendida
		if (!topf && wnorm.y > -0.6) {
			float hx = (n.x > n.z ? wpos.z : wpos.x);
			float mull = joint(hx, 1.5, 0.04);
			float fy = fract(wpos.y / 3.6);
			float spandrel = step(0.78, fy);
			float cellh = hash21(floor(vec2(hx / 1.5, wpos.y / 3.6)));
			vec3 sky = mix(albedo.rgb, albedo2.rgb, smoothstep(0.0, 1.0, fy) * 0.5 + clamp(wpos.y / 120.0, 0.0, 0.5));
			c = mix(sky * (0.85 + 0.3 * cellh), vec3(0.18, 0.2, 0.23), max(mull, spandrel));
			rough = mix(0.06, 0.6, max(mull, spandrel));
			metal = mix(metallic_value, 0.4, max(mull, spandrel));
			emit = vec3(1.0, 0.92, 0.78) * step(0.9, cellh) * (1.0 - spandrel) * (1.0 - mull) * 0.18;
		} else {
			c = vec3(0.26, 0.27, 0.29);
			rough = 0.8; metal = 0.1;
		}
	} else if (pattern == 17) {
		// Fachada de barrio de neón: paneles oscuros, ventanas pequeñas y densas con luces de
		// colores (cálidas, frías, alguna magenta), máquinas de aire bajo algunas ventanas
		c = mix(albedo.rgb, albedo2.rgb, fbm(uv * 0.6) * 0.6);
		if (!topf && wnorm.y > -0.6) {
			float hx = (n.x > n.z ? wpos.z : wpos.x);
			vec2 w = vec2(hx / 2.2, wpos.y / 3.0);
			vec2 f = fract(w);
			float h = hash21(floor(w) + 3.0);
			float win = step(0.2, f.x) * step(f.x, 0.8) * step(0.3, f.y) * step(f.y, 0.82) * step(3.0, wpos.y);
			float ac = step(0.6, h) * step(0.62, f.x) * step(f.x, 0.88) * step(0.08, f.y) * step(f.y, 0.26) * step(3.0, wpos.y);
			vec3 lc = h < 0.35 ? vec3(1.0, 0.78, 0.5) : (h < 0.6 ? vec3(0.55, 0.85, 1.0) : (h < 0.7 ? vec3(1.0, 0.35, 0.8) : vec3(0.0)));
			float lit = step(0.0001, lc.r + lc.g);
			c = mix(c, mix(vec3(0.05, 0.06, 0.08), lc * 0.6, lit), win);
			c = mix(c, vec3(0.6, 0.62, 0.64), ac);
			rough = mix(rough, 0.1, win);
			emit = lc * win * lit * 0.9;
			// Persianas metálicas en la planta baja (tiendas), con rayas
			float shop = 1.0 - step(3.0, wpos.y);
			c = mix(c, vec3(0.32, 0.33, 0.36) * (0.8 + 0.2 * step(0.5, fract(wpos.y * 8.0))), shop * step(0.4, wpos.y) * 0.85);
		}
	} else if (pattern == 18) {
		// Colchoneta / espuma de gimnasio: tela con costuras y relleno abombado
		vec2 q = fract(uv / 1.0);
		float seam = max(joint(uv.x, 1.0, 0.012), joint(uv.y, 1.0, 0.012));
		float puff = 1.0 - 0.18 * dot(q - 0.5, q - 0.5) * 4.0;
		c = albedo.rgb * puff * (1.0 - seam * 0.35);
		c *= 0.96 + 0.04 * vnoise(uv * 24.0);
	} else if (pattern == 19) {
		// Cubierta de hormigón arquitectónico: losas de anchos distintos en cada hilada (sin
		// cuadrícula), tono propio por losa, manchas, juntas finas y de dilatación más marcadas
		c = mix(albedo.rgb, albedo2.rgb, fbm(uv * 0.4) * 0.6);
		c *= 0.93 + 0.07 * vnoise(uv * 7.0);
		if (topf) {
			float row = floor(uv.y / 2.6);
			float rh = hash21(vec2(row, 7.0));
			float sw = mix(2.2, 5.6, rh);
			float off = rh * 9.0;
			float col = floor((uv.x + off) / sw);
			float sh = hash21(vec2(col, row));
			c *= 0.88 + 0.2 * sh;
			if (sh > 0.86) { c *= vec3(0.92, 0.94, 0.97); }
			float stain = smoothstep(0.58, 0.88, fbm(uv * 0.16 + sh * 3.0));
			c *= 1.0 - stain * 0.14;
			float jy = joint(uv.y, 2.6, 0.01);
			float dx = abs(fract((uv.x + off) / sw + 0.5) - 0.5) * sw;
			float jx = 1.0 - smoothstep(0.01, 0.03, dx);
			float ex = joint(uv.y, 13.0, 0.035);
			c *= 1.0 - max(max(jy, jx) * 0.32, ex * 0.55);
		}
	} else if (pattern == 20) {
		// Franjas de peligro (amarillo / negro a 45º) con desgaste
		float d = (n.x > n.z ? wpos.z : wpos.x) + wpos.y + (topf ? wpos.z : 0.0);
		float stp = step(0.5, fract(d * 2.2));
		c = mix(albedo.rgb, albedo2.rgb, stp);
		float wear = smoothstep(0.7, 0.85, fbm(uv * 2.7));
		c = mix(c, vec3(0.35, 0.34, 0.32), wear * 0.5);
	} else if (pattern == 11) {
		float band = 0.5 + 0.5 * sin(wpos.y * 3.0 + TIME * 1.5);
		c = mix(albedo.rgb, albedo2.rgb, band * 0.4);
		emit = albedo2.rgb * 0.35;
	}
	if (tex_mode > 0) {
		vec2 tuv = topf || wnorm.y < -0.6 ? wpos.xz : (n.x > n.z ? wpos.zy : wpos.xy);
		tuv *= tex_scale;
		vec2 tuv2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * tuv * 0.31 + vec2(0.37, 0.71);
		vec3 t1 = texture(tex, tuv).rgb;
		vec3 t2 = texture(tex, tuv2).rgb;
		vec3 t = mix(t1, t2, 0.35);
		if (tex_mode == 2) {
			vec3 tint = c / max(albedo.rgb, vec3(0.02));
			c = mix(c, t * tint * (albedo.rgb / max(tex_avg, vec3(0.02))), tex_strength);
		} else {
			float d = dot(t, vec3(0.333)) / max(dot(tex_avg, vec3(0.333)), 0.02);
			c *= mix(1.0, d, tex_strength);
		}
	}
	// Variación de rugosidad (nada es uniformemente liso) y línea de agua: algas y humedad en
	// lo que toca el mar (solo bajo y = 0,1: no afecta a las calles)
	if (pattern != 14 && pattern != 16 && pattern != 6) {
		rough = clamp(rough * (0.85 + 0.3 * fbm(uv * 0.7 + 1.3)), 0.04, 1.0);
	}
	if (!topf && wpos.y < 0.1 && pattern != 14) {
		float wet = 1.0 - smoothstep(-0.9, 0.1, wpos.y);
		c = mix(c, c * vec3(0.5, 0.58, 0.47), wet * 0.75);
		rough = mix(rough, 0.25, wet * 0.6);
	}
	if (pattern != 6 && pattern != 7 && pattern != 8 && pattern != 11 && pattern != 14 && pattern != 16 && pattern != 18 && pattern != 20 && local_space < 0.5) {
		vec2 gr = grietas(wpos, wnorm, length(VERTEX));
		c = mix(c, c * 1.35 + vec3(0.02), gr.y * 0.45);
		c *= 1.0 - 0.72 * gr.x;
	}
	// Oclusión barata: la base de las piezas (color de vértice) y las caras de abajo, más oscuras
	c *= mix(0.78, 1.0, COLOR.r);
	// Sombra de contacto con la calle: el pie de muros, bancos y obstáculos (a ras de suelo, y = 0)
	if (abs(wnorm.y) < 0.4 && pattern != 14 && wpos.y > -0.3) {
		c *= mix(0.72, 1.0, smoothstep(-0.05, 0.75, wpos.y));
	}
	float lejos = length(VERTEX);
	if (pattern != 14 && pattern != 11) {
		// Los colores de pintura al sol se comen: ninguno queda de plástico recién sacado de la caja
		float lu = dot(c, vec3(0.30, 0.59, 0.11));
		float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
		c = mix(c, vec3(lu), clamp(sat - 0.16, 0.0, 0.5) * 0.62);
		if (local_space < 0.5) c *= 0.90 + 0.20 * fbm(wpos.xz * 0.11 + wpos.y * 0.07);      // el tono cambia de un rincón a otro
	}
	// RELIEVE: lo oscuro está más hondo (juntas, poros, marcos, grano) y el sol lo talla. Solo de cerca, que es donde se ve.
	if (relieve > 0.0 && lejos < 26.0 && pattern != 14 && pattern != 16) {
		float al = dot(c, vec3(0.333)) / max(dot(albedo.rgb, vec3(0.333)), 0.08) * relieve * (1.0 - smoothstep(9.0, 26.0, lejos));
		vec3 px = dFdx(VERTEX), py = dFdy(VERTEX);
		vec3 r1 = cross(py, NORMAL), r2 = cross(NORMAL, px);
		float de = dot(px, r1);
		vec3 g = sign(de) * (dFdx(al) * r1 + dFdy(al) * r2);
		g *= min(1.0, abs(de) * 1.1 / max(length(g), 1e-7));                          // tope: nunca más de unos 48°
		NORMAL = normalize(abs(de) * NORMAL - g);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.35;
	EMISSION = emit;
}
