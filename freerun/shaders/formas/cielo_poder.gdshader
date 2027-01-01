shader_type sky;
// Cielo del santuario: nebulosa, estrellas y, según la forma, una luna violeta o un agujero negro
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float oscura = 0.0;
uniform float agujero = 0.0;
uniform float nova = 0.0;
uniform vec3 astro = vec3(0.5, 0.45, -0.7);
float fb(vec2 p) { return texture(ruido, p).r * 0.55 + texture(ruido, p * 2.3 + 0.3).r * 0.28 + texture(ruido, p * 5.1 + 0.7).r * 0.17; }
void sky() {
	vec3 d = EYEDIR;
	vec2 p = d.xz / (max(d.y, -0.5) + 0.85) * 0.50 + d.y * 0.12;
	float w = fb(p + TIME * 0.0012);
	float n = fb(p * 1.25 + vec2(w, -w) * 0.16);
	float n2 = fb(p * 2.6 + vec2(-w, n) * 0.22 + 3.1);
	float h = clamp(d.y, -0.2, 1.0);
	vec3 az = mix(vec3(0.20, 0.24, 0.50), vec3(0.018, 0.024, 0.085), smoothstep(-0.05, 0.75, h));
	vec3 vi = mix(vec3(0.17, 0.11, 0.42), vec3(0.014, 0.008, 0.045), smoothstep(-0.05, 0.75, h));
	vec3 c = mix(az, vi, oscura);
	c = mix(c, mix(vec3(0.24, 0.13, 0.24), vec3(0.016, 0.008, 0.022), smoothstep(-0.05, 0.6, h)), nova);
	float nu = smoothstep(0.44, 0.82, n);
	c += mix(vec3(0.50, 0.33, 0.24), vec3(0.20, 0.06, 0.50), oscura) * nu * (0.35 + 0.9 * n2) * mix(0.85, 0.35, smoothstep(0.0, 0.9, h));
	c += mix(vec3(0.16, 0.12, 0.34), vec3(0.14, 0.10, 0.48), oscura) * smoothstep(0.46, 0.85, n2) * 0.6;
	c += nova * (vec3(0.80, 0.40, 0.22) * smoothstep(0.44, 0.80, n2 * 0.6 + w * 0.4) * smoothstep(0.45, -0.1, h) * 0.9 + vec3(0.20, 0.06, 0.34) * nu * 0.5);      // nubes bajas encendidas
	c *= 0.55 + 0.75 * smoothstep(0.30, 0.62, w);
	vec2 e = vec2(atan(d.z, d.x) * 90.0, asin(clamp(d.y, -1.0, 1.0)) * 90.0);
	vec2 ce = floor(e), fe = fract(e) - 0.5;
	float az1 = fract(sin(dot(ce, vec2(12.98, 78.23))) * 43758.5);
	vec2 off = (vec2(az1, fract(az1 * 57.3)) - 0.5) * 0.7;
	float es = exp(-dot(fe - off, fe - off) * mix(260.0, 90.0, fract(az1 * 31.0))) * step(0.93, az1) * pow(fract(az1 * 91.7), 2.5) * (0.75 + 0.25 * sin(TIME * 3.0 + az1 * 90.0));
	c += vec3(0.9, 0.88, 1.0) * es * 2.6;
	// el astro
	vec3 a = normalize(astro);
	float co = dot(d, a), an = acos(clamp(co, -1.0, 1.0));
	vec3 ux = normalize(cross(a, vec3(0.0, 1.0, 0.0))), uy = cross(ux, a);
	vec2 q = vec2(dot(d, ux), dot(d, uy));
	float r_l = mix(0.34, 0.085, agujero) * step(0.01, oscura + nova);
	if (r_l > 0.0) {
		float r = an / r_l;
		vec2 s = q / r_l;
		float z = sqrt(max(1.0 - r * r, 0.0));
		vec3 nn = vec3(s, z);
		float crat = fb(s * 0.35 + 5.0) * 0.6 + fb(s * 0.9 + 1.0) * 0.4;
		float luz = clamp(dot(nn, normalize(vec3(-0.62, 0.55, 0.30))), 0.0, 1.0);
		vec3 luna = vec3(0.21, 0.10, 0.40) * (0.05 + luz * 1.15) * (0.45 + 1.15 * crat);
		vec2 sg = vec2(s.x * 0.82 + s.y * 0.57, -s.x * 0.57 + s.y * 0.82);      // la nova: media de galaxia dorada, media violeta, y un cinturón de rocas
		float gal = exp(-pow(sg.y * 2.6 + (crat - 0.5) * 1.6, 2.0));
		vec3 pl = mix(vec3(0.16, 0.06, 0.26), vec3(0.40, 0.16, 0.06), smoothstep(-0.2, 0.5, sg.x + crat - 0.5)) * (0.25 + crat) + vec3(1.0, 0.56, 0.20) * gal * smoothstep(0.42, 0.72, crat) * 1.1;
		luna = mix(luna, pl, nova);
		vec3 dentro = mix(luna, vec3(0.0), agujero);
		float borde = smoothstep(1.015, 0.985, r);
		c = mix(c, dentro, borde);
		float aro = exp(-max(r - 1.0, 0.0) * mix(16.0, 3.6, agujero)) * (1.0 - borde);
		float lado = mix(0.25 + 0.95 * smoothstep(-0.5, 0.9, dot(normalize(s), normalize(vec2(-0.7, 0.6)))), 0.65 + 0.9 * texture(ruido, vec2(atan(s.y, s.x) * 0.32, r * 0.25 - TIME * 0.03)).r, agujero);
		c += vec3(0.62, 0.20, 1.0) * aro * lado * mix(0.55, 1.1, agujero) + vec3(1.0, 0.75, 1.0) * exp(-abs(r - 1.02) * mix(80.0, 20.0, agujero)) * lado * mix(0.75, 1.1, agujero);
	}
	COLOR = c * mix(mix(vec3(0.72, 0.70, 0.74), vec3(0.62), oscura), vec3(0.40, 0.33, 0.36), nova);
}
