shader_type canvas_item;
// Emblema 3D: gira de verdad en perspectiva (con canto), y la luz recorre su relieve.
uniform sampler2D relieve : filter_linear_mipmap;
uniform float giro = 0.0;             // radianes
uniform float barrido = -1.0;
uniform float destello = 0.0;         // blanco puro
uniform float reposo = 0.0;           // brillo lento
uniform float apagado = 0.0;          // logro sin conseguir
uniform vec4 aura : source_color = vec4(0.1, 0.7, 1.0, 1.0);
const float D = 3.4;
vec2 plano(vec2 q, float t, float c, float s) {
	// cara del plano desplazado t por su normal y girado: deshace la perspectiva
	float X = q.x, u = (X * D - t * s * D + X * t * c * -1.0) / (D * c + X * s);
	float z = u * s - t * c;
	return vec2(u, q.y * (D + z) / D);
}
vec4 lee(sampler2D tx, vec2 v) {
	vec2 k = v * 0.5 + 0.5;
	return (k.x < 0.0 || k.x > 1.0 || k.y < 0.0 || k.y > 1.0) ? vec4(0.0) : textureLod(tx, k, 0.0);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float c = cos(giro), s = sin(giro);
	vec4 col;
	vec2 uv = q;
	if (abs(s) < 0.004 && c > 0.0) {
		col = texture(TEXTURE, UV);
	} else {
		c = abs(c) < 0.02 ? 0.02 : c;
		uv = plano(q, 0.0, c, s);
		col = lee(TEXTURE, uv);
		if (c < 0.0) col.rgb = mix(col.rgb * vec3(0.25, 0.32, 0.5), aura.rgb * 0.35, 0.35);
		float l = dot(col.rgb, vec3(0.33));
		col.rgb *= 0.55 + 0.45 * abs(c);
		for (int i = 1; i < 7; i++) {                    // canto
			vec4 e = lee(TEXTURE, plano(q, float(i) * 0.022 * sign(c), c, s));
			vec3 ce = mix(e.rgb * 0.30, vec3(0.75, 0.8, 0.9) * 0.55, 0.35);
			col.rgb = mix(ce * e.a, col.rgb, col.a) ;
			col.a = max(col.a, e.a);
		}
	}
	vec3 n = normalize(texture(relieve, uv * 0.5 + 0.5).rgb * 2.0 - 1.0);
	float fase = reposo * 1.1;
	vec3 lu = normalize(vec3(cos(fase) * 0.75 + s * 2.0, 0.55 + 0.2 * sin(fase * 0.7), 0.62));
	float esp = pow(max(dot(n, lu), 0.0), 26.0) * step(n.z, 0.985);
	col.rgb += esp * 0.55 * vec3(1.0, 0.97, 0.9);
	float dg = (uv.x + uv.y * 0.45);
	float b = (dg - mix(-1.7, 1.9, barrido)) * 5.5;
	float br = (exp(-b * b) + 0.5 * exp(-pow(b + 1.5, 2.0) * 9.0)) * step(0.0, barrido);
	col.rgb += br * (0.75 + 0.6 * (1.0 - n.z)) * vec3(1.0, 0.98, 0.92);
	col.rgb = mix(col.rgb, vec3(dot(col.rgb, vec3(0.3, 0.5, 0.2))) * vec3(0.35, 0.45, 0.7), apagado);
	col.rgb = mix(col.rgb, vec3(1.0), destello);
	COLOR = vec4(col.rgb, col.a * COLOR.a);
}
