shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Burbujas de chispas: gotitas de luz redondas que saltan del punto de apoyo, se frenan enseguida, flotan un poco y revientan.
// INSTANCE_CUSTOM: xyz velocidad (m/s) · w vida (s). COLOR: r retraso (s) · g tamaño · b azar. El vuelo entero se calcula aquí.
uniform float t = 9.0;
uniform vec3 tinte : source_color = vec3(0.10, 0.48, 1.0);
varying float edad;
varying float azar;
void vertex() {
	float s = t - COLOR.r;
	azar = COLOR.b;
	edad = clamp(s / INSTANCE_CUSTOM.w, 0.0, 1.0);
	float m = max(s, 0.0);
	float d = (1.0 - exp(-5.5 * m)) / 5.5;
	vec3 p = INSTANCE_CUSTOM.xyz * d + vec3(sin(m * 9.0 + azar * 40.0) * 0.03 * edad, 0.16 * m * m, cos(m * 8.0 + azar * 23.0) * 0.03 * edad);
	vec3 w = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	float dist = length(CAMERA_POSITION_WORLD - w);
	float g = mix(0.010, 0.032, COLOR.g * COLOR.g) * smoothstep(0.0, 0.08, edad) * (1.0 + 0.5 * smoothstep(0.8, 1.0, edad));
	g = max(g, dist * 0.0016);
	if (s < 0.0 || edad >= 1.0) g = 0.0;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz + vec3(VERTEX.xy * 2.0 * g, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float nucleo = smoothstep(0.42, 0.10, r);
	float borde = smoothstep(0.55, 0.78, r) * smoothstep(1.0, 0.86, r);          // la película de la burbuja
	float vibra = 0.75 + 0.25 * sin(edad * 60.0 + azar * 90.0);
	vec3 frio = mix(tinte, vec3(1.0, 0.74, 0.34), step(0.72, azar));              // una de cada cuatro, dorada como el metal
	ALBEDO = mix(frio * 1.5, vec3(1.0), nucleo * 0.85);
	ALPHA = (nucleo + 0.55 * borde + 0.18 * max(1.0 - r, 0.0)) * vibra * (1.0 - smoothstep(0.78, 1.0, edad));
}
