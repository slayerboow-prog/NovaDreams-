shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
// Boca por dentro. UV2.x: 0 diente · 1 encía · 2 lengua · 3 fondo. UV2.y: 1 = va con la mandíbula. UV.y en la lengua: 0 raíz, 1 punta
uniform float boca = 0.0;
uniform float grito = 0.0;             // boca abierta del todo: la fila de abajo baja con la mandíbula
uniform vec2 fiera = vec2(0.0);        // x las dos filas juntas · y grito
uniform float hueco = 0.0;             // mm entre los labios
uniform float risa = 0.0;              // sonrisa abierta: asoma la fila de arriba entera y la de abajo queda tras el labio
uniform vec2 lengua = vec2(0.0);      // x arriba · y fuera
uniform sampler2D piezas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bulto : filter_linear, repeat_disable;
varying vec2 hoja;
varying vec3 ejx;
varying vec3 ejy;
varying float tipo;
varying float lx;
varying vec2 dondexy;
void vertex() {
	tipo = UV2.x;
	lx = abs(VERTEX.x + 0.0017);
	hoja = vec2(UV.x, clamp(UV.y, 0.004, 0.996) * 0.5 + 0.5 * UV2.y);
	if (tipo < 0.5) { VERTEX.z += (textureLod(bulto, hoja, 0.0).r * 3.5 - 2.0) * 0.001; }
	ejx = (MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz; ejy = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	if (UV2.x > 1.5 && UV2.x < 2.5) {
		float t = UV.y * UV.y;
		VERTEX.z += t * (lengua.y * 0.0105 - 0.001) - 0.001 * (1.0 - UV.y);
		VERTEX.y += t * lengua.x * (0.0035 + 0.0125 * boca) + 0.0014 * abs(min(lengua.y, 0.0)) * (1.0 - UV.y) * 4.0;
		VERTEX.x *= 1.0 - 0.16 * t * max(lengua.y, 0.0);
	}
	if (tipo < 1.5) { VERTEX.x = (VERTEX.x + 0.0030) * 0.96 - 0.0030 + 0.0025; }      // calcado de su foto: el centro de las paletas
	if (tipo > 1.5) { VERTEX.x -= 0.0022; }
	if (tipo > 1.5 && tipo < 2.5) { float bj = max(fiera.y, 0.45 * grito); VERTEX.y -= 0.0080 * bj; VERTEX.z += 0.0040 * bj; VERTEX.x *= 1.0 + 0.12 * smoothstep(6.0, 17.0, hueco) * (1.0 - risa); }      // al gritar la lengua se aplana abajo y se ensancha: llena el suelo de la boca
	if (tipo < 0.5) { VERTEX.z += (UV2.y > 0.5 ? -0.0010 : 0.0042) * risa; }
	if (tipo < 0.5) { VERTEX.y += UV2.y > 0.5 ? mix(mix(0.0046, -0.0080, grito), -0.0110, risa) : mix(0.0046, -0.0008, grito) * (1.0 - risa) + 0.0036 * risa * (1.0 - smoothstep(0.6, 5.0, hueco)); }      // al hablar asoma sólo el filo; al reír, la fila entera
	if (tipo < 0.5) { VERTEX.y += UV2.y > 0.5 ? 0.0100 * fiera.x - 0.0085 * fiera.y : -0.0034 * fiera.x - 0.0016 * fiera.y; VERTEX.z += UV2.y > 0.5 ? 0.0006 * fiera.x : 0.0024 * fiera.x; }
	float an = boca * (tipo < 1.5 ? mix(0.085, 0.24, grito) : 0.21) * UV2.y;
	vec2 q = VERTEX.yz - vec2(1.790, 0.030);
	VERTEX.yz = vec2(q.x * cos(an) - q.y * sin(an), q.x * sin(an) + q.y * cos(an)) + vec2(1.790, 0.030);
	dondexy = VERTEX.xy;
}
float _borde(float x, int c) {      // altura (m) del borde de dentro de cada labio: 0 y 1 riendo (arriba, abajo), 2 y 3 en la sonrisa suave
	if (c == 0) return ((((-5201.14) * x + (-136.77)) * x + (6.2401)) * x + (0.121666)) * x + (1.7559);
	if (c == 1) return ((((-1731.73) * x + (-79.5179)) * x + (17.4405)) * x + (0.13808)) * x + (1.74385);
	if (c == 2) return ((((-6908.02) * x + (-64.043)) * x + (9.38652)) * x + (0.0345573)) * x + (1.75431);
	return ((((-981.377) * x + (6.39929)) * x + (11.5365)) * x + (0.0282433)) * x + (1.74844);
}
float az(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	float luz = mix(0.25, 1.0, max(max(smoothstep(0.5, 7.0, hueco), 0.85 * risa), fiera.x));                  // con la boca casi cerrada entra poca luz
	vec3 c; float ru = 0.35, brillo = 1.0;
	if (tipo < 1.5) {
		vec4 d = texture(piezas, hoja);
		if (d.a < 0.5) { discard; }
		vec2 e = vec2(2.0 / 1024.0, 2.0 / 1124.0);
		vec2 g = vec2(textureLod(bulto, hoja + vec2(e.x, 0.0), 0.0).r - textureLod(bulto, hoja - vec2(e.x, 0.0), 0.0).r, textureLod(bulto, hoja - vec2(0.0, e.y), 0.0).r - textureLod(bulto, hoja + vec2(0.0, e.y), 0.0).r) * 3.5 / 0.18;
		NORMAL = normalize(normalize(NORMAL) - 0.55 * (normalize(ejx) * g.x + normalize(ejy) * g.y));
		c = d.rgb * 1.12 * mix(1.0, 0.62, smoothstep(0.014, 0.026, lx)) * mix(1.0, 0.45, risa * step(0.5, hoja.y));
		float bo = smoothstep(0.6, 5.0, hueco), x = clamp(dondexy.x, -0.029, 0.027);      // los labios montan por delante y dejan su sombra en el esmalte
		float da = mix(_borde(x, 2), _borde(x, 0), bo) - dondexy.y, db = dondexy.y - mix(_borde(x, 3), _borde(x, 1), bo);
		c *= mix(1.0, mix(0.30, 1.0, smoothstep(-0.0004, 0.0052, da)) * mix(0.72, 1.0, smoothstep(-0.0006, 0.0014, db)), risa);
		c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, mix(1.0, 0.80, smoothstep(0.12, 0.30, c.g))) * vec3(1.06, 1.05, 1.05);      // la bombilla de la foto amarillea el esmalte
		c *= mix(vec3(1.0), vec3(0.40, 0.20, 0.20), risa * smoothstep(0.02, 0.14, (d.r - d.g) / max(d.r, 0.01) - 0.25));      // la encía, más oscura y rojiza
		c *= 1.0 - risa * (1.0 - bo) * (0.12 + 0.42 * smoothstep(0.006, 0.015, lx));      // sonriendo suave los de los lados quedan dentro, a la sombra
		brillo = smoothstep(0.0020, 0.0060, da) * (1.0 - risa * step(0.5, hoja.y));
		ru = 0.20;
	}
	else if (tipo < 2.5) {
		c = mix(vec3(0.40, 0.150, 0.165), vec3(0.66, 0.325, 0.350), UV.y) * mix(1.0, 0.30, risa);      // rosa, como la suya
		c *= 0.88 + 0.24 * az(floor(UV * vec2(70.0, 90.0)));
		c *= 1.0 - 0.16 * exp(-pow((UV.x - 0.5) / 0.035, 2.0));
		ru = 0.32;
	} else { c = mix(vec3(0.200, 0.060, 0.064), vec3(0.30, 0.085, 0.092), smoothstep(0.016, 0.024, lx)); ru = 0.7; }
	luz *= tipo < 1.5 ? mix(1.0, 0.62, max(fiera.x, fiera.y)) * mix(1.0, 0.50, max(fiera.x, fiera.y) * smoothstep(0.008, 0.021, lx)) : mix(1.0, tipo < 2.5 ? 0.85 : 0.70, fiera.y);      // la boca es un hueco: los de los lados quedan a la sombra
	// El esmalte dentro de la boca no es blanco de anuncio: está a la sombra de los labios y nunca brilla más que la piel de alrededor.
	if (tipo < 1.5) { c *= mix(0.60, 0.80, max(risa, fiera.x)); luz = min(luz, 0.86); }
	ALBEDO = c * luz;
	EMISSION = c * luz * (tipo < 1.5 ? 0.20 : 0.38) * (tipo > 2.5 ? mix(0.7, 1.3, smoothstep(0.016, 0.024, lx)) : (tipo > 1.5 ? 1.3 : 1.0));      // la boca no refleja el cielo: sólo un poco de luz que rebota dentro
	ROUGHNESS = ru;
	SPECULAR = tipo > 2.5 ? 0.0 : (tipo < 1.5 ? 0.13 : 0.3) * luz * mix(1.0, brillo, risa);
}
// La boca es un hueco: la luz directa (el sol, un foco) casi no entra. Sin esto, a pleno sol los dientes salían blancos como
// una bombilla. Entra una parte pequeña, sin brillo duro, y nunca más que un tope.
void light() {
	float n = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += min(ATTENUATION * LIGHT_COLOR * n * 0.22, vec3(0.55));
}
