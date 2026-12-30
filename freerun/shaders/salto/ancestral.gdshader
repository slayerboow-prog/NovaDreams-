shader_type spatial;
render_mode cull_disabled, fog_disabled;
// La piedra y el oro de un Ancestral. COLOR.rgb: el color; COLOR.a: cuánto oro (0 túnica, 1 oro).
uniform sampler2D grano : source_color, filter_linear_mipmap, repeat_enable;
uniform float escala = 0.55;
uniform vec3 borde : source_color = vec3(1.0, 0.78, 0.5);
// su propia bruma, más ligera que la del mundo: es tan grande que la niebla lo borraría
uniform vec3 bruma : source_color = vec3(0.9, 0.6, 0.45);
uniform float espesor = 0.0;
varying vec3 pm;
varying vec3 nm;

void vertex() {
	pm = VERTEX;
	nm = NORMAL;
}

void fragment() {
	vec3 w = abs(nm);
	w = w * w;
	w /= (w.x + w.y + w.z);
	float g = texture(grano, pm.yz * escala).g * w.x + texture(grano, pm.xz * escala).g * w.y + texture(grano, pm.xy * escala).g * w.z;
	float metal = COLOR.a;
	ALBEDO = COLOR.rgb * mix(0.7, 1.35, g);
	METALLIC = metal * 0.8;
	ROUGHNESS = mix(0.78, 0.34, metal) * mix(1.1, 0.85, g);
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	float lum = dot(COLOR.rgb, vec3(0.4));
	// en lo oscuro de la túnica, el cielo: estrellas que titilan
	vec3 cel = floor(pm * 6.0);
	float cerca = smoothstep(0.22, 0.05, length(fract(pm * 6.0) - 0.5));
	float est = step(0.975, fract(sin(dot(cel, vec3(127.1, 311.7, 74.7))) * 43758.5453)) * cerca * smoothstep(0.12, 0.03, lum) * (1.0 - metal);
	est *= 0.55 + 0.45 * sin(TIME * 1.3 + cel.x * 3.1 + cel.y * 1.7);
	vec3 luz = borde * f * (0.08 + lum * 0.5 + metal * 0.5) + COLOR.rgb * metal * 0.22 + vec3(0.8, 0.85, 1.0) * est * 0.9;
	float nb = 1.0 - exp(-length(VERTEX) * espesor);
	ALBEDO *= 1.0 - nb;
	EMISSION = mix(luz, bruma, nb);
}
