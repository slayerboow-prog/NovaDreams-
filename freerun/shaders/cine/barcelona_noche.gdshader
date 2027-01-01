shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// Barcelona de noche, desde muy arriba: la cuadrícula del Eixample con sus chaflanes y sus farolas, las avenidas más
// claras, la Diagonal cruzándola, el casco antiguo (calles torcidas) junto al puerto, Montjuïc a oscuras y el mar negro.
// Las medidas van en metros: +Z es mar adentro.
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap;
varying vec3 wp;

float h(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wp.xz;
	float costa = 620.0 + 90.0 * sin(p.x / 640.0) + 40.0 * sin(p.x / 170.0 + 1.3);
	float mar = smoothstep(-25.0, 25.0, p.y - costa);
	// la cuadrícula: manzanas de 133 m entre ejes de calle
	vec2 c = p / 133.0;
	vec2 celda = floor(c);
	vec2 f = abs(fract(c) - 0.5) * 133.0;                      // distancia al centro de la manzana, en metros
	float calle = max(f.x, f.y);                               // 66,5 en el eje de la calle
	float chaflan = (f.x + f.y) * 0.7071;                      // los chaflanes: las esquinas, cortadas
	float en_calle = max(smoothstep(55.0, 60.0, calle), smoothstep(78.0, 82.0, chaflan));
	// avenidas: una de cada cuatro, más ancha y más blanca
	float avenida = step(0.5, float(mod(celda.x, 4.0) < 0.5 && f.x > 50.0) + float(mod(celda.y, 5.0) < 0.5 && f.y > 50.0));
	// farolas: puntos a lo largo de las calles
	float a_lo_largo = (f.x > f.y) ? p.y : p.x;
	float farola = smoothstep(0.75, 1.0, cos(a_lo_largo * 6.2832 / 26.0)) * smoothstep(58.0, 64.0, calle);
	vec3 sodio = vec3(1.0, 0.60, 0.24);
	vec3 blanca = vec3(0.92, 0.95, 1.0);
	vec3 luz = mix(sodio, blanca, avenida) * (en_calle * 0.16 + farola * (0.9 + 0.7 * avenida));
	// ventanas encendidas dentro de las manzanas, y el patio interior a oscuras
	float dentro = (1.0 - en_calle) * smoothstep(18.0, 30.0, max(f.x, f.y));
	float vent = step(0.82, h(floor(p / 4.5))) * dentro * (0.4 + 0.6 * h(celda));
	luz += vec3(1.0, 0.78, 0.5) * vent * 0.75;
	// la Diagonal, que lo cruza todo
	float dg = abs((p.y + 0.52 * p.x + 1150.0) * 0.887);
	luz += blanca * smoothstep(26.0, 6.0, dg) * (0.35 + 0.8 * smoothstep(0.6, 1.0, cos((p.x - p.y) * 0.16)));
	// el casco antiguo: sin cuadrícula, calles torcidas y estrechas
	float viejo = smoothstep(560.0, 430.0, length(p - vec2(60.0, 250.0)));
	float torcidas = smoothstep(0.035, 0.0, abs(texture(ruido, p / 520.0).r - 0.5)) + smoothstep(0.03, 0.0, abs(texture(ruido, p / 300.0 + 0.4).g - 0.5));
	vec3 luz_vieja = sodio * (torcidas * 0.8 + step(0.86, h(floor(p / 5.0))) * 0.5);
	luz = mix(luz, luz_vieja, viejo);
	// Montjuïc y los parques: a oscuras
	luz *= 1.0 - 0.94 * smoothstep(520.0, 380.0, length((p - vec2(-1350.0, 380.0)) * vec2(1.0, 1.5)));
	luz *= 0.55 + 0.9 * texture(ruido, p / 2600.0).r;         // barrios más y menos encendidos
	// el mar: negro, con el puerto y algún barco
	vec3 agua = vec3(0.004, 0.008, 0.018) + vec3(0.9, 0.8, 0.6) * step(0.9975, h(floor(p / 14.0))) * smoothstep(900.0, 80.0, p.y - costa) * 0.6;
	agua += sodio * smoothstep(16.0, 0.0, abs(p.y - costa - 20.0)) * 0.5 * step(0.4, cos(p.x * 0.09));
	vec3 col = mix(vec3(0.010, 0.011, 0.016) + luz, agua, mar);
	// lejos, todo se va apagando en la bruma
	float lejos = smoothstep(1500.0, 5200.0, length(p));
	ALBEDO = mix(col, vec3(0.012, 0.016, 0.03), lejos);
}
