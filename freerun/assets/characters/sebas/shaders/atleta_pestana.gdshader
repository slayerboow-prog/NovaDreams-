shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
// Pestañas pelo a pelo: bajan con el párpado (COLOR.r = cuánto se queda). NORMAL lleva la dirección del pelo.
uniform vec4 tinte : source_color = vec4(0.045, 0.034, 0.030, 0.80);
uniform vec3 abajo = vec3(0.0, -1.0, 0.0);
uniform vec3 frente = vec3(0.0, 0.0, 1.0);
uniform float parpadeo = 0.0;
uniform float suelta = 0.0;
uniform float pomulo = 0.0;      // al sonreír suben las de abajo con su párpado
uniform float grueso = 0.000070;      // media anchura en la raíz (m)
// Cejas (COLOR.g > 0,5): suben y se fruncen igual que la piel de debajo (mismas cuentas que atleta_gesto)
uniform vec4 tinte_ceja : source_color = vec4(0.215, 0.180, 0.158, 0.80);
uniform mat4 a_reposo = mat4(1.0);
uniform mat4 de_reposo = mat4(1.0);
uniform vec3 cara = vec3(0.0);
uniform float hay_cara = 0.0;
uniform vec2 fiera = vec2(0.0);      // x dientes apretados · y grito (las mismas cuentas que la piel)
varying float ceja;
varying float fino;
uniform float baja = 0.0;      // al mirar abajo, el párpado de abajo cede con el ojo y hace su curva
float _cede(vec3 o) {      // curva calcada de su foto desde abajo (m, + baja): el centro cede con el ojo y el lagrimal queda alto
	bool der = o.x > -0.0033; float u = 1000.0 * (der ? 0.02527 - o.x : o.x + 0.03195), y = 1000.0 * (o.y - 1.8194);      // u (mm) crece hacia la nariz
	float ye = (der ? -4.2 : -5.0) + 1.1 * smoothstep(0.0, 7.0, u), h = y - ye;
	float al = der ? 1.4 : 3.3, ab = (der ? 1.55 : 1.45) * smoothstep(der ? -16.0 : -13.0, der ? -1.0 : 0.0, u) * (1.0 - smoothstep(4.5, 11.5, u)) - al * smoothstep(der ? 7.5 : 8.0, 14.5, u) - (der ? 0.55 * exp(-(u - 11.0) * (u - 11.0) / 7.0) : 0.0);
	float ar = -al * smoothstep(4.0, 14.5, u);
	float d = mix(ab * smoothstep(-13.0, -1.0, h), ar * (1.0 - smoothstep(1.0, 6.5, h)), smoothstep(0.8, 2.4, h));
	return 0.001 * d * (1.0 - smoothstep(15.5, 24.0, u)) * smoothstep(0.115, 0.135, o.z);
}
void vertex() {
	ceja = COLOR.g;
	if (ceja > 0.5 && hay_cara > 0.5) {
		vec3 p = (a_reposo * vec4(VERTEX, 1.0)).xyz; float ax = abs(p.x), oy = p.y;
		float ce = smoothstep(1.8265, 1.8350, oy) * (1.0 - smoothstep(1.850, 1.885, oy));
		float fr = smoothstep(1.829, 1.839, oy) * (1.0 - smoothstep(1.848, 1.868, oy)) * exp(-(ax - 0.015) * (ax - 0.015) / 0.000196);
		float del = smoothstep(0.075, 0.12, p.z);
		p.y += 0.0055 * ce * del * cara.y * mix(0.15, 1.1, smoothstep(0.012, 0.040, ax));
		p += vec3(-sign(p.x) * 0.0026 * smoothstep(0.0, 0.01, ax), -0.0036, 0.0010) * fr * del * cara.z;
		float fz = max(fiera.x, fiera.y);
		if (fz > 0.001) {
			float ex = p.x + 0.0033, ex_ = abs(ex), cj = smoothstep(1.8200, 1.8330, oy) * (1.0 - smoothstep(1.846, 1.876, oy)) * del;
			p.y -= fz * cj * (mix(0.0066, 0.0040, smoothstep(0.012, 0.050, ex_)) + 0.0030 * exp(-(ex_ - 0.036) * (ex_ - 0.036) / 0.000169));
			p.x -= fz * 0.0030 * sign(ex) * cj * smoothstep(0.004, 0.012, ex_) * (1.0 - smoothstep(0.022, 0.044, ex_));
			p.z += fz * 0.0012 * cj;
		}
		VERTEX = (de_reposo * vec4(p, 1.0)).xyz;
	}
	vec3 lr = (a_reposo * vec4(VERTEX, 1.0)).xyz; float par_ = parpadeo;      // igual que la piel del párpado
	if (ceja < 0.5 && hay_cara > 0.5) { par_ = parpadeo - min(pomulo, 1.0) * (1.0 - suelta) * (1.0 - parpadeo) * (lr.x > 0.0 ? 0.074 : 0.048);
	VERTEX += (frente * 0.0016 - abajo * mix(0.0005, 0.0011, suelta)) * min(pomulo, 1.0) * (1.0 - parpadeo) * smoothstep(1.800, 1.810, lr.y) * (1.0 - smoothstep(1.8145, 1.8178, lr.y)) * exp(-(abs(lr.x + 0.0033) - 0.0286) * (abs(lr.x + 0.0033) - 0.0286) / 0.00013225) * smoothstep(0.10, 0.12, lr.z);      // y el borde de abajo sube un poco
	}
	if (ceja < 0.5 && hay_cara > 0.5 && baja > 0.0) { float ce_ = _cede(lr) * baja; VERTEX += abajo * ce_ - frente * 0.38 * max(ce_, 0.0); }
	VERTEX += (abajo * 0.0132 + frente * (0.0010 + 0.0040 * (1.0 - parpadeo))) * (1.0 - COLOR.r) * par_;
	vec3 ojo = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz - VERTEX;
	float px = length(ojo) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float w = grueso * mix(1.0, 0.66, COLOR.b) * (COLOR.g > 0.5 ? 0.62 : 1.0) * (1.0 - 0.80 * UV.y), w2 = max(w, 0.45 * px);
	fino = w / w2;      // más fina que un píxel: se aclara en vez de engordar
	vec3 lado = cross(NORMAL, ojo); VERTEX += lado / max(length(lado), 1e-6) * (UV.x - 0.5) * 2.0 * w2;
	NORMAL = normalize(ojo);
}
void fragment() {
	vec4 t = ceja > 0.5 ? vec4(tinte_ceja.rgb * mix(0.30, 1.9, pow((ceja - 0.6) / 0.4, 2.2)), tinte_ceja.a) : tinte;
	ALBEDO = t.rgb; ALPHA = clamp(fino * 1.25, 0.0, 1.0) * t.a; ROUGHNESS = 0.7; SPECULAR = 0.1; }
