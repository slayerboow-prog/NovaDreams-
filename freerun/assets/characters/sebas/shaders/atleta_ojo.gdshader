shader_type spatial;
// Ojo vivo: iris con fibras y anillo oscuro, cada ojo de su color, hundido bajo la córnea; blanco con venillas; sombra del
// párpado y reflejo húmedo. Los iris van centrados en la abertura de cada ojo (con la mirada un poco abierta: al frente).
uniform vec4 centros = vec4(-0.02748, 1.82753, 0.02744, 1.82638);     // x,y del derecho y del izquierdo (m, en reposo)
uniform vec3 iris_d : source_color = vec3(0.172, 0.122, 0.106);      // lado del lunar de la nariz: castaño claro
uniform vec3 iris_i : source_color = vec3(0.074, 0.058, 0.053);       // el otro: castaño casi negro
uniform vec2 pupila = vec2(0.00165, 0.00160);
uniform vec2 mirada = vec2(0.0);           // hacia dónde mira (m sobre el ojo)
uniform float parpadeo = 0.0;
const float R = 0.00565;
float az(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ru(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(az(i), az(i + vec2(1, 0)), f.x), mix(az(i + vec2(0, 1)), az(i + vec2(1, 1)), f.x), f.y); }
uniform float cruce = 0.0;                 // los dos ojos se cierran hacia el punto que miran (m sobre el ojo)
uniform vec3 abajo = vec3(0.0, -1.0, 0.0);
uniform vec3 frente = vec3(0.0, 0.0, 1.0);
varying vec3 v_ar;
varying vec3 v_fr;
void vertex() { VERTEX -= frente * 0.0024 * smoothstep(0.55, 1.0, parpadeo);      // al cerrar, el globo se retira y no asoma por el párpado
	mat3 m = mat3(MODELVIEW_MATRIX); v_ar = m * -abajo; v_fr = m * frente; }
void fragment() {
	bool der = UV.x < 0.5;
	// de coordenadas de textura a metros en reposo
	float y = der ? 0.0 : 0.0;
	float yb = (1.8270 - (UV.y - 0.5) / 32.05);
	float xb = der ? (UV.x - 0.6963) / 15.917 : (UV.x - 0.2703) / 15.964;
	vec2 c = der ? centros.xy : centros.zw;
	vec2 q = vec2(xb, yb) - c;
	vec3 v = VIEW;
	// lo que se desplaza el iris por estar hundido, según el eje del ojo (y no la malla): mirando a la cámara, la pupila va en su centro
	vec3 ar = normalize(v_ar), fr = normalize(v_fr), la = cross(ar, fr);
	float vz = max(dot(v, fr), 0.45);
	vec2 mi = vec2(mirada.x, mirada.y * 0.35 - 0.0003) + vec2(der ? -cruce : cruce, 0.0);      // medido en sus fotos: el iris descansa en el párpado de abajo y sube y baja poco
	mi.x += der ? 0.0009 : 0.0;
	vec2 p = q - vec2(-mi.x, mi.y);      // la malla ya no va en espejo
	float rs = length(p);
	float dentro = 1.0 - smoothstep(R * 0.94, R * 1.04, rs);
	vec2 ang = mi / 0.0105, tv = clamp(vec2(-(dot(v, la) / vz - ang.x), dot(v, ar) / vz - ang.y), vec2(-1.2), vec2(1.2));
	vec2 h = p - tv * 0.0011 * (1.0 - smoothstep(0.0, R, rs) * 0.6);      // el iris está más hondo que la córnea
	float r = length(h) / R, an = atan(h.y, h.x);
	vec3 base = der ? iris_d : iris_i;
	float pu = (der ? pupila.x : pupila.y) / R;
	float fib = ru(vec2(an * 14.0, r * 2.5)) * 0.6 + ru(vec2(an * 34.0, r * 4.0 + 7.0)) * 0.4;
	float cor = exp(-pow((r - pu - 0.13) / 0.10, 2.0));          // corona alrededor de la pupila
	vec3 iris = base * (0.84 + 0.36 * fib) * (1.0 + 0.16 * cor);
	iris *= mix(1.0, 0.34, smoothstep(0.78, 1.0, r));             // anillo limbar
	iris *= 0.55 + 0.95 * smoothstep(0.75, -0.75, h.y / R + 0.25 * h.x / R);           // la luz de arriba se recoge abajo
	iris = mix(iris * 0.16, iris, smoothstep(pu - 0.09, pu + 0.10, r));
	float lado = abs(q.x) / 0.0135;
	vec3 blanco = mix(vec3(0.540, 0.500, 0.475), vec3(0.47, 0.33, 0.30), smoothstep(0.52, 1.02, lado));
	blanco *= 1.0 - 0.16 * smoothstep(0.72, 0.9, ru(vec2(q.x * 900.0, q.y * 2600.0 + ru(q * 700.0) * 3.0))) * smoothstep(0.35, 0.9, lado) * vec3(0.2, 1.0, 1.0);
	blanco *= 1.0 - 0.35 * (1.0 - smoothstep(R, R * 1.18, rs));
	float hacia_nariz = der ? q.x : -q.x;
	float lagr = smoothstep(0.0072, 0.0105, hacia_nariz - q.y * 0.2);      // lagrimal: rosado y húmedo
	blanco = mix(blanco, vec3(0.36, 0.195, 0.190) * (der ? 1.0 : 0.78) * (0.72 + 0.56 * ru(q * 1500.0)), lagr * 0.92);
	blanco *= 1.0 - 0.16 * smoothstep(0.35, 0.95, lado);      // el globo se redondea hacia los lados
	vec3 col = mix(blanco, iris, dentro);
	// sombra de los párpados siguiendo su curva: arriba ancha, abajo una línea húmeda muy suave
	float som = smoothstep(-0.0002, 0.0040, 0.0050 - 32.0 * q.x * q.x - q.y - 0.010 * parpadeo);
	float som2 = smoothstep(0.0000, 0.0017, q.y + 0.0043 - (hacia_nariz > 0.0 ? 0.0019 * smoothstep(0.0, 0.0065, hacia_nariz) : 10.0 * q.x * q.x));
	som = max(som, 0.95 * lagr); som2 = max(som2, 0.7 * lagr);      // el lagrimal no se queda negro
	col *= mix(0.40, 1.0, som) * mix(vec3(0.70, 0.60, 0.57), vec3(1.0), som2) * mix(mix(0.72, 1.0, lagr), 1.0, 1.0 - smoothstep(0.62, 1.10, lado));
	ALBEDO = col;
	// córnea abombada
	vec3 T = normalize(TANGENT), B = normalize(BINORMAL);
	NORMAL = normalize(NORMAL + (T * p.x + B * p.y) / R * 0.42 * dentro);
	NORMAL = normalize(mix(NORMAL, normalize(VIEW + vec3(0.0, 0.35, 0.0)), 0.75 * lagr));      // carnosidad abultada: recoge la luz de frente
	ROUGHNESS = mix(mix(0.22, 0.06, dentro), 0.45, lagr);
	SPECULAR = mix(0.45, 0.18, lagr);
	// reflejo de cielo y ventana: húmedo, sin depender de dónde esté el sol
	vec3 rf = reflect(-v, NORMAL);
	float cielo = smoothstep(0.25, 0.95, (INV_VIEW_MATRIX * vec4(rf, 0.0)).y);
	// ventana reflejada: grande, cruza el iris y se parte por el marco
	vec2 w = rf.xy / max(rf.z, 0.2);
	vec2 a = (p - vec2(0.0015, 0.0015)) / vec2(0.00125, 0.00105); a.x = -a.x + a.y * 0.15;      // pegada al iris: igual desde cualquier ángulo
	float vent = 0.72 * smoothstep(1.0, 0.25, length(vec2(pow(abs(a.x), 1.5), pow(abs(a.y), 1.5)))) * mix(0.55, 1.0, smoothstep(-0.9, 0.9, a.y));
	vec2 e = (w - vec2(0.46, 0.02)) / vec2(0.12, 0.36); e.x -= 0.5 * e.y * e.y;
	float ven2 = smoothstep(1.0, 0.6, abs(e.x)) * smoothstep(1.0, 0.7, abs(e.y));
	EMISSION = (vec3(0.92, 0.94, 1.0) * (0.52 * vent * mix(0.08, 1.0, dentro) + 0.13 * ven2 * mix(0.15, 1.0, dentro) + 0.05 * cielo * (1.0 - lagr) + 0.26 * smoothstep(0.00042, 0.00012, length((vec2(hacia_nariz, q.y) - vec2(0.0118, -0.0019)) * vec2(0.6, 1.0))))) * mix(0.35, 1.0, som);
}
