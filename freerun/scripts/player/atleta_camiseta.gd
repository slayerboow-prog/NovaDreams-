class_name AtletaCamiseta
extends SkeletonModifier3D
## Física de la camiseta. Es una red ligera de 24 puntos (8 tiras de dos tramos en el torso y 4 por manga) con peso, inercia
## y rozamiento del aire en coordenadas del mundo: no se estira, puede arrugarse y resbala por el cuerpo. Boca abajo se va
## hacia el pecho; al caer se levanta; al aterrizar baja y se asienta. El tope de cada punto es la superficie del cuerpo que
## tiene debajo, movida con los mismos huesos que el pantalón: la tela se separa o resbala, pero nunca se mete dentro.

const GRAV := Vector3(0, -9.8, 0)
const AIRE := 1.1            # freno del aire (1/s): empuja la tela hacia atrás al correr y hacia arriba al caer
const ROCE := 5.0            # la tela acompaña al cuerpo por rozamiento (1/s)
const FORMA := 26.0          # vuelta a la forma cosida (1/s²)
const FORMA_MANGA := 150.0
const LARGO_A := 0.14
const LARGO_B := 0.155
const MANGA_LARGO := 0.154
static var entallada := false      # la camiseta del personaje privado ya viene cosida a su cuerpo
var RECOGE := 0.06 if entallada else 0.3          # lo que sube la manga con el codo doblado del todo
var R_CODO := 0.045 if entallada else 0.072        # antebrazo junto al codo, con holgura para la tela
var MANGA_JUEGO := 0.016 if entallada else 0.05    # lo más que se separa la boca de la manga de su sitio
const SUBE_ALTO := 0.42      # con el brazo por encima de la cabeza la manga resbala hacia el hombro y se ciñe
const CINE_ALTO := 0.14
const CORTA := 1.05          # largo del tramo de abajo: la camiseta tapa la cintura y cae sobre la cadera
var CINE := [0.0, 0.0] if entallada else [0.012, 0.026]     # lo que se ciñen al cuerpo la mitad y el bajo respecto a la prenda cosida (m)
const VUELO := [0.035, 0.03]     # lo más que se despegan del cuerpo la mitad y el bajo
const VUELO_AIRE := [0.03, 0.05]     # y lo que se hincha además por detrás corriendo deprisa
const RESBALA := [0.06, 0.17]    # lo más que resbalan por él
## Qué huesos mueven el cuerpo bajo cada punto [cadera, vientre, muslo de su lado, el otro] (medido en el modelo):
## lado, detrás-lado, detrás, delante-lado, delante
const PISO := [
	[[0.36, 0.07, 0.57, 0.0], [0.54, 0.11, 0.35, 0.0], [0.78, 0.08, 0.07, 0.07], [0.38, 0.10, 0.52, 0.0], [0.72, 0.14, 0.07, 0.07]],
	[[0.08, 0.0, 0.92, 0.0], [0.12, 0.0, 0.88, 0.0], [0.10, 0.0, 0.45, 0.45], [0.04, 0.0, 0.96, 0.0], [0.08, 0.0, 0.46, 0.46]]]
## Al flexionar la cadera abultan glúteos y muslos: cuánto se aparta la tela (m con el muslo a 90°), por caso
const BULTO := [[0.024, 0.018, 0.016, 0.020, 0.012], [0.040, 0.034, 0.028, 0.044, 0.026]]
const HONDO := [[0.045, 0.035], [0.02, 0.012]]      # lo que se aparta además la tela con el cuerpo agrupado del todo (lado, diagonales)
const CINTURA := [0.04, 0.045]
const TIRA := [0, 1, 2, 1, 0, 3, 4, 3]      # qué caso es cada una de las 8 tiras (0 = su izquierda, 2 = espalda, 6 = delante)
const IZQ := [true, true, true, false, false, false, true, true]

## Muslo con el pantalón puesto (medido en el modelo): radio por detrás, de lado y por delante (m).
const MUSLO := [0.102, 0.104, 0.160]

const PLIEGUE := 1.45          # flexión de cadera (rad) desde la que la tela queda pellizcada

var _b := {}                 # huesos del cuerpo
var _rinv := {}              # inversa de su reposo
var _h := PackedInt32Array()        # hueso a y b de cada tira, y mangas
var _rb := []                       # sus bases en reposo
var _r0 := PackedVector3Array()     # reposo: arranque, mitad, bajo
var _r1 := PackedVector3Array()
var _r2 := PackedVector3Array()
var _n := PackedVector3Array()      # hacia fuera, por tira
var _p := PackedVector3Array()      # 0-7 mitad, 8-15 bajo, 16-23 mangas
var _v := PackedVector3Array()
var _t := PackedVector3Array()      # tope en el cuerpo de cada punto (este fotograma)
var _aro := PackedFloat32Array()
var _cad := PackedVector3Array()     # cadera y rodilla de cada pierna en reposo
var _rod := PackedVector3Array()
var _hom := PackedVector3Array()
var _cod := PackedVector3Array()     # codo y muñeca de cada brazo en reposo
var _mun := PackedVector3Array()
var _listo := false
var _pel0 := Vector3.ZERO
var _hora := 0.0
var _vel := Vector3.ZERO     # velocidad del cuerpo suavizada: el aire que se come la camiseta al correr o caer
## La rodilla empuja la tela al subir, pero al bajar no se la lleva: se separa, queda un instante en el aire y cae a su ritmo.
const CAE_TELA := 1.15       # m/s, lo más deprisa que cae una tela ligera (la frena el aire)
const SUELTA := 0.17         # m, lo más que se queda por encima del muslo que baja
var _suelta := PackedFloat32Array()      # 0-1 por punto del bajo
var _vp0 := PackedVector3Array()
var _tira := 0.0             # 0-1, cuánto tira ese aire
var posa := 0.0              # 0-1: pose sostenida con el pecho sobre el muslo: sin brisa, y el faldón de delante queda doblado dentro del pliegue
var _baja: Array[Vector3] = []
var _baja_t := 0.0
var _junta := 0.0            # cuánto cae la tela toda a una: dura un poco más que la onda
var rafaga := 0.0            # 0-1: la onda del pisotón: aire de abajo arriba que infla el bajo
var bola := 0.0              # 0-1: agrupado en el aire: el bajo de la espalda envuelve los glúteos (seguía recto y acababa en pico)
var sujeta := 0.0            # 0-1: cambio de dirección violento: el bajo ondea pero no se da la vuelta ni enseña el forro
var suelo := -INF           # altura del suelo (mundo) cuando está rodando, sentado o tendido: la tela se posa en él

static func crear(sk: Skeleton3D) -> AtletaCamiseta:
	if sk.find_bone("tela_c0_b") < 0:
		return null
	var m := AtletaCamiseta.new()
	m.name = "Camiseta"
	sk.add_child(m)
	m._prepara(sk)
	return m

func _prepara(sk: Skeleton3D) -> void:
	for n in ["pelvis", "spine_01", "spine_02", "spine_03", "thigh_l", "thigh_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r"]:
		_b[n] = sk.find_bone(n)
		_rinv[n] = sk.get_bone_global_rest(_b[n]).affine_inverse()
	for k in 8:
		var a := sk.find_bone("tela_c%d_a" % k)
		var b := sk.find_bone("tela_c%d_b" % k)
		_h.append(a)
		_h.append(b)
		var gb := sk.get_bone_global_rest(b)
		_r0.append(sk.get_bone_global_rest(a).origin)
		var n := Vector3(gb.origin.x, 0, gb.origin.z).normalized()
		var c: float = [1.0, 0.7, 0.35, 0.7, 0.9][TIRA[k]]      # más de los lados: es lo que la abría como una falda
		_r1.append(gb.origin - n * CINE[0] * c)
		_r2.append(gb.origin + gb.basis.y.normalized() * LARGO_B * CORTA - n * CINE[1] * c)
		_n.append(n)
	for l in ["l", "r"]:
		for k in 4:
			var a := sk.find_bone("tela_m%d_%s" % [k, l])
			var g := sk.get_bone_global_rest(a)
			_h.append(a)
			_r0.append(g.origin)
			_r1.append(g.origin + g.basis.y.normalized() * MANGA_LARGO)
	for i in _h:
		_rb.append(sk.get_bone_global_rest(i).basis)
	for l in ["l", "r"]:
		_cad.append(sk.get_bone_global_rest(sk.find_bone("thigh_" + l)).origin)
		_rod.append(sk.get_bone_global_rest(sk.find_bone("calf_" + l)).origin)
	for l in ["l", "r"]:
		_hom.append(sk.get_bone_global_rest(sk.find_bone("upperarm_" + l)).origin)
		_cod.append(sk.get_bone_global_rest(sk.find_bone("lowerarm_" + l)).origin)
		_mun.append(sk.get_bone_global_rest(sk.find_bone("hand_" + l)).origin)
	_p.resize(24)
	_v.resize(24)
	_t.resize(24)
	_aro.resize(16)
	_suelta.resize(8)
	_vp0.resize(8)
	for i in 8:
		_aro[i] = _r1[i].distance_to(_r1[(i + 1) % 8])
		_aro[8 + i] = _r2[i].distance_to(_r2[(i + 1) % 8])

## Brisa: aire suave que va y viene a rachas y mece la tela aun estando quieto (aceleración, m/s²). Cada tira va a su ritmo.
static func brisa(t: float, fase: float) -> Vector3:
	var racha := 0.45 + 0.35 * sin(t * 0.61) + 0.30 * sin(t * 0.23 + 1.7) * sin(t * 0.97)
	var a := 0.9 + 0.35 * sin(t * 0.17)
	return Vector3(cos(a), 0.10, sin(a)) * maxf(racha, 0.0) * (1.0 + 0.45 * sin(t * 2.3 - fase) + 0.25 * sin(t * 3.9 - fase * 1.7))

func _process_modification() -> void:
	var sk := get_skeleton()
	var dt := get_process_delta_time()
	if sk == null or dt <= 0.0:
		return
	var W := sk.global_transform
	var esc := W.basis.get_scale().x
	W = Transform3D(W.basis.orthonormalized(), W.origin / esc)      # metros del modelo
	var T := {}
	for n in _b:
		T[n] = W * sk.get_bone_global_pose(_b[n]) * (_rinv[n] as Transform3D)
	var pel: Transform3D = T.pelvis
	var hondo := [0.0, 0.0]      # agrupado del todo (backflip): el pantalón arrugado en la ingle abulta hacia los lados
	# Más allá de PLIEGUE el muslo ya aprieta la tela contra la barriga: ahí se queda, no la empuja a través del tronco
	var abre := smoothstep(1.3, 2.3, (T.thigh_l as Transform3D).basis.y.angle_to((T.thigh_r as Transform3D).basis.y))      # una pierna delante y la otra muy atrás: el pliegue de la cadera doblada empuja el faldón
	for l in 2:
		var n := "thigh_l" if l == 0 else "thigh_r"
		var m: Transform3D = T[n]
		var an := pel.basis.y.angle_to(m.basis.y)
		hondo[l] = smoothstep(PLIEGUE + 0.15, 2.1, an)
		if m.basis.y.dot(pel.basis.z) < 0.0: hondo[l] = maxf(hondo[l], 1.4 * abre * smoothstep(0.9, 1.5, an))
		if an > PLIEGUE:
			var eje := pel.basis.y.cross(m.basis.y).normalized()
			var c := m * _cad[l]
			var g := Basis(eje, -(an - PLIEGUE) * 0.8)
			T[n] = Transform3D(g * m.basis, c + g * (m.origin - c))
	var s1: Transform3D = T.spine_01
	var s2: Transform3D = T.spine_02
	var pec: Transform3D = T.spine_03
	var viejo := _t.duplicate()
	var anc := PackedVector3Array()      # de dónde cuelga cada tira
	var cose := PackedVector3Array()     # forma cosida: entre el pecho y la cadera
	var nor := PackedVector3Array()
	cose.resize(16)
	nor.resize(16)
	var flex := []      # 0 pierna estirada · 1 muslo a 90°
	for l in ["thigh_l", "thigh_r"]:
		flex.append(minf(pel.basis.y.angle_to((T[l] as Transform3D).basis.y) / (PI * 0.5), 1.2))
	for k in 8:
		anc.append(pel * _r0[k] * 0.1 + s1 * _r0[k] * 0.45 + s2 * _r0[k] * 0.45)
		if TIRA[k] == 0 or TIRA[k] == 3:      # la ingle llega hasta la cintura
			anc[k] += (pel.basis * _n[k] * 0.4 + s1.basis * _n[k] * 0.6).normalized() * CINTURA[0 if TIRA[k] == 0 else 1] * float(hondo[0 if IZQ[k] else 1])
		var m1: Transform3D = T.thigh_l if IZQ[k] else T.thigh_r
		var m2: Transform3D = T.thigh_r if IZQ[k] else T.thigh_l
		for a in 2:
			var fx: float = maxf(flex[0], flex[1]) if TIRA[k] == 2 else flex[0 if IZQ[k] else 1]
			var w: Array = PISO[a][TIRA[k]]
			if a == 1 and (TIRA[k] == 1 or TIRA[k] == 2):      # muy agrupado, el bajo de la espalda se queda con los glúteos
				var c := 0.55 * smoothstep(0.45, 1.0, fx)
				w = [w[0] + (1.0 - w[0]) * c, 0.0, w[2] * (1.0 - c), w[3] * (1.0 - c)]
			var r := _r1[k] if a == 0 else _r2[k]
			_t[a * 8 + k] = pel * r * w[0] + s1 * r * w[1] + m1 * r * w[2] + m2 * r * w[3]
			nor[a * 8 + k] = (pel.basis * _n[k] * w[0] + s1.basis * _n[k] * w[1] + m1.basis * _n[k] * w[2] + m2.basis * _n[k] * w[3]).normalized()
			_t[a * 8 + k] += nor[a * 8 + k] * (float(BULTO[a][TIRA[k]]) * (sqrt(fx) if TIRA[k] == 0 or TIRA[k] >= 3 else fx))      # delante y al lado el muslo empuja en cuanto se dobla
			if TIRA[k] != 2 and TIRA[k] != 4:
				_t[a * 8 + k] += nor[a * 8 + k] * HONDO[a][0 if TIRA[k] == 0 else 1] * float(hondo[0 if IZQ[k] else 1])
			cose[a * 8 + k] = (pec * r).lerp(pel * r, 0.55)
	# En cuclillas o sentado la espalda de la camiseta se recoge sobre los glúteos: el bajo sube y no cuelga como una tabla
	var cuc := smoothstep(0.55, 1.05, maxf(flex[0], flex[1]))
	for k in [1, 2, 3]:
		_t[8 + k] = _t[8 + k].lerp(_t[k], (0.55 if k == 2 else 0.4) * cuc)
		cose[8 + k] = cose[8 + k].lerp(_t[8 + k], cuc)
	var hecho := bola * smoothstep(0.2, 0.65, minf(flex[0], flex[1]))
	for k in 8:
		_t[16 + k] = (T.upperarm_l if k < 4 else T.upperarm_r) * _r1[8 + k]
	if not _listo or viejo[0].distance_to(_t[0]) > 1.2:      # arranque o cambio de sitio
		_listo = true
		for i in 24:
			_p[i] = _t[i]
			_v[i] = Vector3.ZERO
		viejo = _t.duplicate()
	var vpel := PackedVector3Array()      # velocidad del bajo si sólo se moviera la cadera
	for k in 8:
		var q := pel * _r2[k]
		var vq := (q - _vp0[k]) / maxf(dt, 0.001)
		_vp0[k] = q
		var vt := (_t[8 + k] - viejo[8 + k]) / maxf(dt, 0.001)
		vpel.append(vq if (vq - vt).length() < 14.0 else vt)
		var baja := smoothstep(0.25, 1.2, (vpel[k] - vt).dot(pel.basis.y.normalized())) * (1.0 - maxf(hondo[0], hondo[1])) if TIRA[k] != 1 and TIRA[k] != 2 else 0.0
		_suelta[k] = maxf(baja, _suelta[k] - dt / 0.38)
	var pasos := clampi(ceili(dt * 70.0), 1, 3)
	var h := minf(dt, 0.05) / pasos
	var g := GRAV / esc
	_hora += dt
	var vc := (pel.origin - _pel0) / maxf(dt, 0.001)
	_pel0 = pel.origin
	if vc.length() < 40.0: _vel = _vel.lerp(vc, 1.0 - exp(-9.0 * dt))
	_tira = smoothstep(1.5, 8.0, _vel.length())
	var viento := -_vel.normalized() if _tira > 0.0 else Vector3.ZERO
	var y_suelo := (suelo + 0.02) / esc if suelo > -INF else -INF
	var roce := 1.0 - exp(-ROCE * h)
	var aire := exp(-AIRE * h)
	# el cuerpo se mueve también entre pasos: los topes van con él
	for s in pasos:
		var u := float(s + 1) / pasos
		var ant := _p.duplicate()
		for i in 24:
			var vm := (_t[i] - viejo[i]) / maxf(dt, 0.001)
			var atras := vm * (dt * (1.0 - u))
			var meta := (cose[i] if i < 16 else _t[i]) - atras
			var su: float = _suelta[i - 8] if i > 7 and i < 16 else 0.0
			var v := _v[i].lerp(vm.lerp(vpel[i - 8], su) if su > 0.0 else vm, roce) * aire
			v += (g + brisa(_hora, float(i % 8) * 0.8) * (0.9 if i < 8 else 1.8) * (1.0 - posa) / esc + (meta - _p[i]) * (FORMA * (1.0 - 0.7 * su) if i < 16 else FORMA_MANGA)) * h
			if rafaga > 0.0 and i < 16:
				v += (Vector3.UP * 165.0 + nor[i] * 42.0) * rafaga * (0.75 if i < 8 else 1.0) * (1.0 + 0.5 * sin(_hora * 23.0 + float(i % 8) * 1.7)) / esc * h
			if _tira > 0.0:
				# El aire aplasta la tela contra el lado que da la cara y la hincha y la hace ondear por detrás y por los costados;
				# las ondas bajan del pecho al bajo, y cada tira va a su aire
				var nn: Vector3 = nor[i] if i < 16 else (_t[i] - (T.upperarm_l if i < 20 else T.upperarm_r) * _cod[0 if i < 20 else 1]).normalized()
				var lee := nn.dot(viento)
				var baja := 1.0 if i < 8 else 2.0
				var onda := sin(_hora * 17.0 - baja * 1.5 + float(i % 8) * 1.9) + 0.6 * sin(_hora * 27.0 - baja * 2.1 - float(i % 8) * 1.3)
				var fuerza := ((maxf(lee, 0.0) * 13.0 + minf(lee + 0.25, 0.0) * 9.0) + onda * (1.2 + 3.5 * maxf(lee, 0.0))) * (0.6 if i < 8 else 1.0)
				v += (nn * fuerza + viento * 7.0) * _tira * (1.0 if i < 16 else 2.2) / esc * h
			if su > 0.0:
				var cae := vpel[i - 8].y - v.y - CAE_TELA / esc
				if cae > 0.0: v.y += cae * su
			_p[i] += v * h
		for it in 3:
			for k in 8:
				var d := _p[k] - anc[k]
				var l := maxf(d.length(), 0.001)
				var m := maxf(LARGO_A * 1.03, _t[k].distance_to(anc[k]))
				_p[k] = anc[k] + d * (clampf(l, LARGO_A * 0.45, m) / l)
				d = _p[8 + k] - _p[k]
				l = maxf(d.length(), 0.001)
				m = maxf(LARGO_B * CORTA * 1.03, _t[8 + k].distance_to(_t[k]))
				d *= (l - clampf(l, LARGO_B * CORTA * 0.6, m)) / l
				_p[8 + k] -= d * 0.8
				_p[k] += d * 0.2
			for a in 2:      # la tela alrededor no se estira
				for k in 8:
					var i := a * 8 + k
					var j := a * 8 + (k + 1) % 8
					var d := _p[j] - _p[i]
					var l := d.length()
					var m := maxf(_aro[i] * 1.06, _t[i].distance_to(_t[j]))
					if l > m:
						d *= 0.5 * (l - m) / l
						_p[i] += d
						_p[j] -= d
			for k in 8:      # del pecho al bajo en una curva: sin quiebro a media altura
				_p[k] = _p[k].lerp(anc[k].lerp(_p[8 + k], LARGO_A / (LARGO_A + LARGO_B * CORTA)), 0.3)
			for i in 16:      # tope del cuerpo
				var a := 0 if i < 8 else 1
				var piso := _t[i] - (_t[i] - viejo[i]) * (1.0 - u)
				var d := _p[i] - piso
				var f := d.dot(nor[i])
				_p[i] = piso + nor[i] * clampf(f, 0.0, (SUELTA * (_suelta[i - 8] if i > 7 else 0.5 * _suelta[i]) * maxf(nor[i].dot(pel.basis.y.normalized()), 0.0) + rafaga * (0.03 + 0.20 * a) + VUELO[a] * (0.55 * (1.0 - 0.75 * cuc) if TIRA[i % 8] == 1 or TIRA[i % 8] == 2 else 1.0) + VUELO_AIRE[a] * _tira * clampf(nor[i].dot(viento), 0.0, 1.0))) + (d - nor[i] * f).limit_length(RESBALA[a] + rafaga * rafaga * (0.15 + 0.30 * a) + SUELTA * (_suelta[i - 8] if i > 7 else 0.0) * (1.0 - 0.65 * cuc))
				if _p[i].y < y_suelo:
					# el cuerpo está encima: la tela se recoge sobre él hacia la cintura (no asoma por detrás)
					var c := anc[i % 8]
					var sube := clampf((y_suelo - _p[i].y) / maxf(c.y - _p[i].y, 0.001), 0.0, 0.85)
					var pegada := piso.lerp(c, sube) + nor[i] * 0.012
					_p[i] = _p[i].lerp(c, sube).lerp(pegada, 0.7)
					_p[i].y = maxf(_p[i].y, y_suelo)
			_desdobla(T, flex)
			if it > 0:
				_muslos(T)
		for k in 8:
			var i := 16 + k
			var piso := _t[i] - (_t[i] - viejo[i]) * (1.0 - u)
			var d := (_p[i] - piso).limit_length(MANGA_JUEGO + 0.022 * _tira)
			# la boca se abre hacia fuera, pero no se mete en el brazo: con la inercia el lado de delante lo atravesaba
			var br: Transform3D = T.upperarm_l if k < 4 else T.upperarm_r
			var cd: Vector3 = (T.lowerarm_l if k < 4 else T.lowerarm_r) * _cod[0 if k < 4 else 1]
			var ej := (cd - br * _hom[0 if k < 4 else 1]).normalized()
			var ra := piso - cd
			ra = (ra - ej * ra.dot(ej)).normalized()
			d -= ra * minf(d.dot(ra) - 0.004, 0.0)
			_p[i] = _codo(T, k, piso + d)
		for i in 24:
			_v[i] = ((_p[i] - ant[i]) / h).limit_length(30.0)
	_muslos(T)
	# Es un tubo de algodón: cuelga recto del pecho al bajo. La mitad nunca se queda metida en la cintura con el bajo abierto debajo (campana)
	for k in 8:
		var recta := anc[k].lerp(_p[8 + k], LARGO_A / (LARGO_A + LARGO_B * CORTA))
		var falta := (recta - _p[k]).dot(nor[k])
		if falta > 0.0: _p[k] += nor[k] * falta * 0.9
	if posa > 0.0:      # el muslo tendido aprieta el faldón contra la barriga: no asoma por el otro lado
		for k in [6, 7]: _p[8 + k] = _p[8 + k].lerp(_p[k].lerp(anc[k], 0.35), 0.85 * posa)
		for k in [3, 4, 5]: _p[8 + k] = _p[8 + k].lerp(_p[k], 0.75 * posa)      # y el del otro costado se recoge en la cintura: la cadera plegada lo sacaba hacia fuera como una lengüeta
	if sujeta > 0.0:
		for k in 8:
			var m1: Transform3D = T.thigh_l if IZQ[k] else T.thigh_r
			var tope := 0.35 if TIRA[k] >= 3 else (0.35 if TIRA[k] == 1 or TIRA[k] == 2 else 0.55)
			tope = lerpf(tope, (0.66 if TIRA[k] == 2 else (0.52 if TIRA[k] == 1 else 0.32)), rafaga * rafaga)      # se levanta y enseña la cintura, pero no se planta tiesa por encima de la espalda
			var c0 := (pel * _r1[k] - pel * _r0[k]).normalized()
			_p[k] = anc[k] + _no_vuelve(_p[k] - anc[k], c0, minf(tope, lerpf(0.6, 0.50 if TIRA[k] == 2 or TIRA[k] == 1 else 0.26, rafaga * rafaga)), LARGO_A * 0.8)
			var cae := (pel * _r2[k] - pel * _r1[k]).normalized().slerp((m1 * _r2[k] - m1 * _r1[k]).normalized(), 0.2 if TIRA[k] == 1 or TIRA[k] == 2 else 0.5)
			_p[8 + k] = _p[k] + _no_vuelve(_p[8 + k] - _p[k], cae, tope, LARGO_B * 0.85)
		var q := _p.duplicate()      # el bajo es una sola costura: se mueve en onda, no en picos sueltos
		for k in 8:
			var ve := ((q[8 + (k + 1) % 8] - q[(k + 1) % 8]) + (q[8 + (k + 7) % 8] - q[(k + 7) % 8])) * 0.5
			var vo := ((_t[8 + (k + 1) % 8] - _t[(k + 1) % 8]) + (_t[8 + (k + 7) % 8] - _t[(k + 7) % 8])) * 0.5
			_p[8 + k] += (ve - vo - (q[8 + k] - q[k] - _t[8 + k] + _t[k])) * 0.45 * sujeta
		_junta = maxf(smoothstep(0.05, 0.4, rafaga), _junta - dt / 0.5)
		# después de la onda baja como un paracaídas: de la cintura al muslo en un fotograma parecía un corte
		for k in 8:
			var cu := (_p[8 + k] - _p[k]).normalized()
			if _baja.size() == 8 and _baja_t > 0.0:
				var cb := (pel.basis.orthonormalized() * (_baja[k] as Vector3)).normalized()
				var gi := cb.angle_to(cu)
				var va := 7.0 + 7.0 * maxf(gi - 0.5, 0.0)      # cuanto más arriba se ha quedado, más deprisa cae: por detrás tardaba 22 fotogramas y parecía un lazo
				if gi > va * dt and gi < 3.0 and cu.dot(pel.basis.y) < cb.dot(pel.basis.y): _p[8 + k] = _p[k] + cb.slerp(cu, va * dt / gi) * _p[8 + k].distance_to(_p[k])
		if _junta > 0.02:      # y el borde levantado, redondo: la tira más alta arrastra a sus vecinas en vez de acabar en punta
			for pasada in 3:      # (ninguna tira se queda arriba sola mientras sus vecinas ya han caído)
				q = _p.duplicate()
				for k in 8:
					var ka := (k + 1) % 8
					var kb := (k + 7) % 8
					var me := ((q[8 + ka] - q[ka]).normalized() + (q[8 + kb] - q[kb]).normalized()).normalized()
					var yo := q[8 + k] - q[k]
					var red := 0.5 * _junta
					_p[8 + k] = q[k] + yo.normalized().slerp(me, red).normalized() * lerpf(yo.length(), (q[8 + ka].distance_to(q[ka]) + q[8 + kb].distance_to(q[kb])) * 0.5, red)
		if rafaga > 0.02: _baja_t = 0.25
	if hecho > 0.0:
		# Hecho una bola la tela va tirante: dobla en la cintura y sigue el trasero del pantalón (los mismos huesos que él).
		# Recta hasta el bajo sobresalía un palmo por detrás y acababa en pico.
		for k in 8:
			if k == 5 or k == 6 or k == 7: continue
			var m1: Transform3D = T.thigh_l if IZQ[k] else T.thigh_r
			var m2: Transform3D = T.thigh_r if IZQ[k] else T.thigh_l
			for a in 2:
				var w: Array = PISO[a][TIRA[k]]
				var r := _r1[k] if a == 0 else _r1[k].lerp(_r2[k], 0.15)
				var q: Vector3 = pel * r * w[0] + s1 * r * w[1] + m1 * r * w[2] + m2 * r * w[3]
				q += nor[a * 8 + k] * ((0.012 if TIRA[k] != 0 else 0.03) if a == 0 else 0.0)      # el borde se remete: no asoma en punta
				if a == 1: q = q.lerp((m1 * _cad[0 if IZQ[k] else 1].lerp(_rod[0 if IZQ[k] else 1], 0.25)).lerp(m2 * _cad[1 if IZQ[k] else 0].lerp(_rod[1 if IZQ[k] else 0], 0.25), 0.25), 0.1)
				_p[a * 8 + k] = _p[a * 8 + k].lerp(q, hecho * (1.0 if k == 2 else (0.1 if TIRA[k] == 0 else 0.6)))
	_baja_t = maxf(_baja_t - dt, 0.0)
	_baja.resize(8)
	for k in 8: _baja[k] = pel.basis.orthonormalized().inverse() * (_p[8 + k] - _p[k]).normalized()
	_avisa_muslos(sk)
	# huesos
	var inv := W.affine_inverse()
	var ma := s1.interpolate_with(s2, 0.3)
	var mbl := pel.interpolate_with(T.thigh_l, 0.5)
	var mbr := pel.interpolate_with(T.thigh_r, 0.5)
	for k in 8:
		_pon(sk, inv, k * 2, ma, anc[k], _p[k], LARGO_A, _n[k])
		_pon(sk, inv, k * 2 + 1, pel if k == 2 or k == 6 else (mbl if IZQ[k] else mbr), _p[k], _p[8 + k], LARGO_B, _n[k])
	for k in 8:
		var br: Transform3D = T.upperarm_l if k < 4 else T.upperarm_r
		_pon(sk, inv, 16 + k, br, br * _r0[8 + k], _p[16 + k], MANGA_LARGO)

## Un tramo no se aparta de por donde cuelga más de `tope` (rad) ni se encoge por debajo de `corto`
func _no_vuelve(d: Vector3, cae: Vector3, tope: float, corto: float) -> Vector3:
	var l := d.length()
	if l < 0.001: return cae * corto
	var n := d / l
	var an := cae.angle_to(n)
	if an > tope: n = cae.slerp(n, tope / an) if an < 3.0 else cae
	return d.lerp(n * maxf(l, corto), sujeta)

## La tela de la malla (material de la camiseta): recibe dónde está cada muslo para quedarse por fuera punto por punto, no sólo en las tiras.
var tela: ShaderMaterial
func _avisa_muslos(sk: Skeleton3D) -> void:
	if tela == null: return
	var a := []
	var b := []
	var f := []
	var x := []
	var ang := []
	var arr := sk.get_bone_global_pose(_b.pelvis).basis.orthonormalized() * (_rinv.pelvis as Transform3D).basis.orthonormalized()
	for l in 2:
		var n := "thigh_l" if l == 0 else "thigh_r"
		var m := sk.get_bone_global_pose(_b[n]) * (_rinv[n] as Transform3D)
		var c := m * _cad[l]
		var r := m * _rod[l]
		var e := (r - c).normalized()
		var fr := (m.basis * Vector3.BACK).slide(e).normalized()
		var la := e.cross(fr).normalized()
		if la.dot(m.basis * Vector3.RIGHT) < 0.0: la = -la
		# hecho una bola (las dos rodillas al pecho) los muslos aprietan la tela contra la barriga: ahí manda el pliegue de siempre
		ang.append(arr.y.angle_to(m.basis.y))
		a.append(Vector4(c.x, c.y, c.z, 1.0)); b.append(Vector4(r.x, r.y, r.z, 1.0))
		f.append(Vector4(fr.x, fr.y, fr.z, 0.0)); x.append(Vector4(la.x, la.y, la.z, 0.0))
	var bola := 1.0 - smoothstep(1.5, 1.9, minf(ang[0], ang[1]))
	for l in 2: b[l].w = bola * (1.0 - smoothstep(2.3, 2.6, ang[l]))
	tela.set_shader_parameter("muslo_a", a); tela.set_shader_parameter("muslo_b", b)
	tela.set_shader_parameter("muslo_f", f); tela.set_shader_parameter("muslo_x", x)

## Con el codo muy doblado, el antebrazo y el pico del codo empujan la boca de la manga: se aparta y se recoge, no la atraviesan.
func _codo(T: Dictionary, k: int, p: Vector3) -> Vector3:
	var l := 0 if k < 4 else 1
	var a: Vector3 = (T.upperarm_l if l == 0 else T.upperarm_r) * _r0[8 + k]
	var c: Vector3 = (T.lowerarm_l if l == 0 else T.lowerarm_r) * _cod[l]
	var m: Vector3 = (T.lowerarm_l if l == 0 else T.lowerarm_r) * _mun[l]
	var ang: float = (T.upperarm_l if l == 0 else T.upperarm_r).basis.y.angle_to((T.lowerarm_l if l == 0 else T.lowerarm_r).basis.y)
	var dobla := smoothstep(0.7, 1.9, ang)
	var cierra := smoothstep(0.75, 1.25, ang)      # casi estirado el brazo no hay pliegue: empujar ahí pasaba la tela de un lado al otro y asomaba la piel
	var alza := smoothstep(0.2, 0.9, (c - (T.upperarm_l if l == 0 else T.upperarm_r) * _hom[l]).normalized().dot((T.spine_03 as Transform3D).basis.y.normalized()))
	p = a + (p - a) * (1.0 - maxf(RECOGE * dobla, SUBE_ALTO * alza))
	var h: Vector3 = (T.upperarm_l if l == 0 else T.upperarm_r) * _hom[l]
	p += (Geometry3D.get_closest_point_to_segment(p, h, c) - p) * CINE_ALTO * alza
	p += (p - Geometry3D.get_closest_point_to_segment(p, h, c)).normalized() * 0.014 * dobla      # recogida, la tela hace bulto
	for vuelta in 2:
		for u: float in [0.7, 1.0]:
			var q := a.lerp(p, u)
			var cer := Geometry3D.get_closest_point_to_segment(q, c, m)
			var d := q - cer
			var ab := (m - c).normalized()
			var n := (a - c) - ab * (a - c).dot(ab)      # del antebrazo hacia el hombro: la tela se queda siempre a ese lado
			if cer.distance_to(c) > 0.015 and n.length() > 0.03:
				n = n.normalized()
				var lado := (d - n * d.dot(n)).length()
				if lado < R_CODO: p += n * cierra * (maxf(sqrt(R_CODO * R_CODO - lado * lado) - d.dot(n), 0.0) / u)
			elif d.length() < R_CODO: p += d.normalized() * ((R_CODO - d.length()) / u)
	return p

## Al levantarse, el bajo de delante no se queda doblado hacia arriba en el pliegue de la cadera: resbala por el muslo hacia
## la rodilla. Muy agrupado no actúa (ahí el muslo sí lo aprieta contra la barriga).
func _desdobla(T: Dictionary, flex: Array) -> void:
	var eje := [(T.thigh_l * _rod[0] - T.thigh_l * _cad[0]).normalized(), (T.thigh_r * _rod[1] - T.thigh_r * _cad[1]).normalized()]
	for k in [4, 5, 6, 7, 0]:
		var l := 0 if IZQ[k] else 1
		var fx: float = minf(flex[0], flex[1]) if k == 6 else flex[l]
		var w := smoothstep(0.15, 0.35, fx) * (1.0 - smoothstep(0.86, 1.0, maxf(flex[0], flex[1]) if k == 6 else flex[l]))
		if w <= 0.0:
			continue
		var e: Vector3 = (eje[0] + eje[1]).normalized() if k == 6 else eje[l]
		var falta := LARGO_B * CORTA * 0.75 - (_p[8 + k] - _p[k]).dot(e)
		if falta > 0.0:
			_p[8 + k] += e * (falta * 0.4 * w * (1.0 - _suelta[k]))

## Choque con los muslos: cada tira, la mitad de su tramo de abajo y los puntos entre tiras vecinas quedan por fuera de
## cada pierna. Se empuja hacia la cara del muslo que mira a esa tira: delante, la tela sube con la rodilla.
func _muslos(T: Dictionary) -> void:
	for l in 2:
		var M: Transform3D = T.thigh_l if l == 0 else T.thigh_r
		var a: Vector3 = M * _cad[l]
		var eje: Vector3 = M * _rod[l] - a
		var largo := eje.length()
		eje /= largo
		var fuera := PackedVector3Array()
		for k in 8:
			var n := M.basis * _n[k]
			fuera.append((n - eje * n.dot(eje)).normalized())
		for k in 8:
			var j := (k + 1) % 8
			_choca(8 + k, 8 + k, a, eje, largo, fuera[k], _gordo(_n[k]))
			_choca(k, 8 + k, a, eje, largo, fuera[k], _gordo(_n[k]))
			var m := (fuera[k] + fuera[j]).normalized()
			_choca(8 + k, 8 + j, a, eje, largo, m, _gordo((_n[k] + _n[j]) * 0.5))
			_choca(k, k, a, eje, largo, fuera[k], _gordo(_n[k]))
			_choca(k, j, a, eje, largo, m, _gordo((_n[k] + _n[j]) * 0.5))

func _gordo(n: Vector3) -> float:
	return lerpf(MUSLO[1], MUSLO[2] if n.z > 0.0 else MUSLO[0], minf(absf(n.z) * 1.15, 1.0))

func _choca(i: int, j: int, a: Vector3, eje: Vector3, largo: float, fuera: Vector3, radio: float) -> void:
	var q := (_p[i] + _p[j]) * 0.5 - a
	var u := q.dot(eje) / largo
	if u < 0.0 or u > 1.0:
		return
	var r := q - eje * (u * largo)
	var R := radio * (1.0 - 0.15 * maxf(u - 0.6, 0.0)) * smoothstep(-0.05, 0.12, u)
	var c := r.length_squared() - R * R
	if c >= 0.0:
		return
	var b := r.dot(fuera)
	var s := minf(-b + sqrt(b * b - c), 0.16)
	_p[i] += fuera * s
	if j != i:
		_p[j] += fuera * s

## Lleva el hueso i de a hasta b, con el menor giro posible y encogiéndolo a lo largo si la tela se arruga.
func _pon(sk: Skeleton3D, inv: Transform3D, i: int, marco: Transform3D, a: Vector3, b: Vector3, largo: float, fuera := Vector3.ZERO) -> void:
	var B: Basis = marco.basis * (_rb[i] as Basis)
	var d := b - a
	var l := d.length()
	var y := B.y.normalized()
	if l > 0.001:
		d /= l
		if fuera != Vector3.ZERO:      # se dobla siempre hacia fuera, como una bisagra: ni al darse la vuelta se retuerce
			var n := marco.basis * fuera
			n = (n - y * n.dot(y)).normalized()
			var g := atan2(d.dot(n), d.dot(y))
			if g < -1.9:
				g += TAU
			var q := Basis(y.cross(n).normalized(), g)
			B = q * B
			y = q * y
		if y.dot(d) > -0.995:
			B = Basis(Quaternion(y, d)) * B
	sk.set_bone_global_pose(_h[i], inv * Transform3D(Basis(B.x, B.y * clampf(l / largo, 0.4, 1.6), B.z), a))
