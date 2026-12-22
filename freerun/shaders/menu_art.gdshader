shader_type canvas_item;
// Arte del menú de modalidades con movimiento: zonas que se mecen (palmeras, árboles), ondean
// (banderas y pancartas), fluyen (cascadas), flotan (islas, dirigible) o parpadean (neones).
// zr[i] = rectángulo en UV (x0, y0, x1, y1) · zp[i] = (tipo, amplitud, velocidad, fase)
// tipos: 0 mecer · 1 ondear · 2 fluir · 3 flotar · 4 parpadear

uniform vec4 zr[10];
uniform vec4 zp[10];
uniform int zn = 0;
// Páginas por capas: máscara del cielo y tira de nubes en bucle (pasan por detrás de los edificios)
uniform bool layered = false;
uniform sampler2D sky_mask : filter_linear, repeat_disable;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform float mist = 0.0;                  // niebla baja que se desliza
uniform float rays = 0.0;                  // rayos de sol que barren la escena
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

vec4 cloud(vec2 uv, float y0, float hgt, float speed, float off) {
	vec2 c = vec2(uv.x * 1.777 / (hgt * 8.0) + off - TIME * speed, (uv.y - y0) / hgt);
	c.y += sin(uv.x * 9.0 + TIME * 0.25 + off * 9.0) * 0.012;      // respiran un poco
	vec4 k = texture(clouds, c);
	k.a *= step(0.0, c.y) * step(c.y, 1.0);
	return k;
}

float box(vec2 l) {
	return smoothstep(0.0, 0.18, l.x) * smoothstep(1.0, 0.82, l.x) * smoothstep(0.0, 0.18, l.y) * smoothstep(1.0, 0.82, l.y);
}

void fragment() {
	vec2 uv = UV;
	float bright = 1.0;
	float fall = 0.0;
	vec2 fph = vec2(0.0);
	for (int i = 0; i < 10; i++) {
		if (i >= zn) break;
		vec4 r = zr[i];
		vec2 l = (UV - r.xy) / (r.zw - r.xy);
		if (l.x < 0.0 || l.x > 1.0 || l.y < 0.0 || l.y > 1.0) continue;
		vec4 p = zp[i];
		float t = TIME * p.z + p.w;
		int k = int(p.x + 0.5);
		if (k == 0) {
			float w = pow(1.0 - l.y, 1.6) * smoothstep(0.0, 0.2, l.x) * smoothstep(1.0, 0.8, l.x) * smoothstep(1.0, 0.75, l.y);
			uv.x += (sin(t) * 0.7 + sin(t * 2.3 + l.y * 6.0) * 0.3) * p.y * w;
			uv.y += sin(t * 1.7) * p.y * 0.25 * w;
		} else if (k == 1) {
			float w = box(l) * (0.3 + 0.7 * l.x);
			uv.y += sin(t - l.x * 9.0) * p.y * w;
			bright += sin(t - l.x * 9.0 + 1.2) * 0.08 * w;
		} else if (k == 2) {
			float w = box(l);
			fall = w;                                 // agua que cae: dos muestras que bajan y se relevan
			fph = fract(vec2(TIME * p.z * 0.35, TIME * p.z * 0.35 + 0.5));
			bright += (sin(l.y * 26.0 - t * 2.2 + sin(l.x * 13.0) * 1.5) * 0.5 + 0.5) * 0.12 * w;
		} else if (k == 3) {
			uv.y += sin(t) * p.y * box(l);
		} else {
			float f = 0.5 + 0.5 * sin(t) * sin(t * 2.7 + 1.0);
			bright += (f - 0.5) * p.y * box(l);
		}
	}
	vec4 c = texture(TEXTURE, uv);
	if (fall > 0.0) {
		vec3 a = texture(TEXTURE, uv - vec2(0.0, (fph.x - 0.5) * 0.045)).rgb;
		vec3 b = texture(TEXTURE, uv - vec2(0.0, (fph.y - 0.5) * 0.045)).rgb;
		c.rgb = mix(c.rgb, mix(a, b, abs(fph.x - 0.5) * 2.0), fall);
	}
	c.rgb *= bright;
	if (layered) {
		float m = texture(sky_mask, uv).r;
		vec4 a = cloud(UV, 0.02, 0.17, 0.0035, 0.37);
		vec4 b = cloud(UV, 0.03, 0.30, 0.0075, 0.0);
		c.rgb = mix(c.rgb, mix(c.rgb, a.rgb, 0.75), a.a * m * 0.8);
		c.rgb = mix(c.rgb, b.rgb, b.a * m);
		if (mist > 0.0) {
			float f = texture(clouds, vec2(UV.x * 0.22 - TIME * 0.006, 0.5 + 0.5 * sin(UV.x * 3.0 + UV.y * 4.0))).a;
			float n = 0.5 + 0.5 * sin(UV.x * 11.0 - TIME * 0.35 + sin(UV.y * 17.0 + TIME * 0.2) * 1.6);
			float band = smoothstep(0.66, 0.80, UV.y) * smoothstep(1.0, 0.86, UV.y);
			c.rgb = mix(c.rgb, vec3(0.80, 0.90, 1.0), band * (n * 0.65 + f * 0.35) * mist);
		}
		if (rays > 0.0) {
			float d = UV.x * 1.777 + UV.y * 0.75;
			float r = pow(0.5 + 0.5 * sin(d * 7.0 - TIME * 0.22), 6.0) + 0.6 * pow(0.5 + 0.5 * sin(d * 12.0 + TIME * 0.16 + 2.0), 8.0);
			c.rgb += vec3(1.0, 0.95, 0.8) * r * rays * smoothstep(0.95, 0.0, UV.y);
		}
	}
	COLOR = c * tint;                         // (COLOR ya trae la textura: multiplicarlo oscurecía el arte)
}
