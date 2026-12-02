shader_type spatial;
// Materiales del mundo de PROFECT FREERUNN, procedurales y baratos (sin texturas: perfecto para
// móvil y web). Coordenadas de mundo con proyección triplanar simple. Patrones:
//   0 pintura/estuco · 1 hormigón (juntas de panel) · 2 asfalto · 3 roca caliza (estratos)
//   4 arena · 5 ladrillo · 6 fachada de cristal con ventanas · 7 césped/hojas · 8 metal
//   9 madera · 10 baldosa · 11 acento morado (brilla un poco)
//   12 fachada mediterránea: estuco con ventanas (cristal oscuro, marco claro, contraventanas de
//      color), zócalo más oscuro y cornisa por planta · 13 losas de plaza grandes (piedra clara)

uniform vec4 albedo : source_color = vec4(0.8, 0.8, 0.8, 1.0);
uniform vec4 albedo2 : source_color = vec4(0.6, 0.6, 0.6, 1.0);
uniform int pattern = 0;
uniform float scale = 1.0;
uniform float roughness_value = 0.85;
uniform float metallic_value = 0.0;
uniform vec4 shutter : source_color = vec4(0.25, 0.42, 0.36, 1.0);   // contraventanas (patrón 12)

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
	} else if (pattern == 1) {
		c = mix(albedo.rgb, albedo2.rgb, fbm(uv * 0.5) * 0.7);
		c *= 0.92 + 0.08 * vnoise(uv * 9.0);
		float j = max(joint(uv.x, 1.5, 0.012), joint(uv.y, 1.5, 0.012));
		c *= 1.0 - j * 0.25;
	} else if (pattern == 2) {
		float s = vnoise(uv * 14.0);
		c = mix(albedo.rgb, albedo2.rgb, step(0.78, s) * 0.8 + fbm(uv * 0.3) * 0.3);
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
	} else if (pattern == 9) {
		float plank = joint(uv.x, 0.18, 0.006);
		c = mix(albedo.rgb, albedo2.rgb, vnoise(vec2(uv.x * 6.0, uv.y * 0.6)) * 0.7);
		c *= 1.0 - plank * 0.35;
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
		}
	} else if (pattern == 13) {
		vec2 q = uv / vec2(1.2, 0.8);
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		float j = max(joint(q.x * 1.2, 1.2, 0.01), joint(uv.y, 0.8, 0.008));
		float stn = hash21(floor(q));
		c = mix(albedo.rgb, albedo2.rgb, stn * 0.6 + fbm(uv * 0.8) * 0.3);
		c *= 0.93 + 0.07 * vnoise(uv * 12.0);
		c *= 1.0 - j * 0.35;
	} else if (pattern == 11) {
		float band = 0.5 + 0.5 * sin(wpos.y * 3.0 + TIME * 1.5);
		c = mix(albedo.rgb, albedo2.rgb, band * 0.4);
		emit = albedo2.rgb * 0.35;
	}
	// Oclusión barata: la base de las piezas (color de vértice) y las caras de abajo, más oscuras
	c *= mix(0.78, 1.0, COLOR.r);
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.35;
	EMISSION = emit;
}
