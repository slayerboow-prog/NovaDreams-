shader_type canvas_item;
// Arte del menú de modalidades con movimiento: zonas que se mecen (palmeras, árboles), ondean
// (banderas y pancartas), fluyen (cascadas), flotan (islas, dirigible) o parpadean (neones).
// zr[i] = rectángulo en UV (x0, y0, x1, y1) · zp[i] = (tipo, amplitud, velocidad, fase)
// tipos: 0 mecer · 1 ondear · 2 fluir · 3 flotar · 4 parpadear

uniform vec4 zr[10];
uniform vec4 zp[10];
uniform int zn = 0;

float box(vec2 l) {
	return smoothstep(0.0, 0.18, l.x) * smoothstep(1.0, 0.82, l.x) * smoothstep(0.0, 0.18, l.y) * smoothstep(1.0, 0.82, l.y);
}

void fragment() {
	vec2 uv = UV;
	float bright = 1.0;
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
			uv.x += sin(l.y * 70.0 - t * 1.0) * p.y * w;
			bright += (sin(l.y * 40.0 - t * 1.3) * 0.5 + 0.5) * 0.10 * w;
		} else if (k == 3) {
			uv.y += sin(t) * p.y * box(l);
		} else {
			float f = 0.5 + 0.5 * sin(t) * sin(t * 2.7 + 1.0);
			bright += (f - 0.5) * p.y * box(l);
		}
	}
	vec4 c = texture(TEXTURE, uv);
	COLOR = vec4(c.rgb * bright, c.a) * COLOR;
}
