class_name AtletaSubida
extends RefCounted
## POSTURA AL SUBIR UN MURO BAJO (ver Subida): los dos pies van a su sitio exacto y se quedan clavados mientras cargan peso.

var h: HumanModel
var sk: Skeleton3D
var w := 0.0
var fase := 0.0                        # medias zancadas, para que los brazos vayan contra las piernas
var _pie := {}                         # lado -> puntera al empezar
var _aire := {}                        # lado -> puntera del pie de atrás al despegar
var _iba := false

func _init(modelo: HumanModel) -> void:
	h = modelo
	sk = h.skeleton

func aplica(e: Subida, dt: float) -> void:
	w = move_toward(w, 1.0 if e.act else 0.0, dt / (0.1 if e.act else 0.16))
	if w <= 0.0:
		_iba = false
		return
	var g := sk.global_transform
	if e.act and not _iba:
		_aire.clear()
		for sd in ["l", "r"]:
			_pie[sd] = g * sk.get_bone_global_pose(sk.find_bone("ball_" + sd)).origin
	_iba = e.act
	var x := (h.global_position - e.canto).dot(e.dir) if e.act else e.x_fin
	x = clampf(x, e.x0, e.x_fin)
	if not e.act:
		w = minf(w, 0.999)
	# reparto del paso: -1 apoyado abajo, 0 encima del primer pie, 1 encima del segundo
	fase = e.primero + (-1.0 + (x - e.x0) / maxf(Subida.PIE - e.x0, 0.05) if x < Subida.PIE else (x - Subida.PIE) / maxf(e.seg - Subida.PIE, 0.35))
	var sube := smoothstep(e.x_sube, e.x_arriba, x)
	# el tronco se adelanta para poner el peso sobre la pierna de arriba y se endereza con ella
	var carga := sin(PI * clampf((x - e.x0) / (e.x_arriba - e.x0), 0.0, 1.0)) * e.alto / 0.5
	var eje := (g.basis.orthonormalized().inverse() * Vector3.UP.cross(e.dir)).normalized()
	for q in [["spine_01", 0.2], ["spine_03", 0.08], ["neck_01", -0.14]]:
		var bi := sk.find_bone(q[0])
		var tb := sk.get_bone_global_pose(bi)
		tb.basis = Basis(eje, float(q[1]) * w * carga) * tb.basis
		sk.set_bone_global_pose(bi, tb)
	var der := e.dir.cross(Vector3.UP)
	var centro := e.canto + der * (h.global_position - e.canto).dot(der)
	var arr := Vector3.UP * e.alto
	for sd in ["l", "r"]:
		var lado := centro + der * (0.09 if sd == "r" else -0.09)
		var bola: Vector3
		var cab := 0.0                                      # cabeceo: + = punta abajo
		if (sd == "r") == (e.primero == 1):
			# PRIMER PIE: rodilla arriba, pasa el canto por encima y se planta entero
			var de: Vector3 = _pie[sd]
			var va := lado + e.dir * Subida.PIE + arr
			var q := clampf((x - e.x0) / maxf(e.x_apoya - e.x0, 0.05), 0.0, 1.0)
			bola = de.lerp(va, pow(q, 1.35))
			bola.y = lerpf(de.y, va.y, smoothstep(0.0, 0.6, q)) + sin(PI * q) * 0.1
			cab = lerpf(0.45, -0.12, smoothstep(0.0, 0.5, q)) + 0.12 * smoothstep(0.8, 1.0, q)
			if x > e.x_arriba:                              # el cuerpo ya ha pasado: empieza a despegar el talón
				cab = 0.55 * smoothstep(e.x_arriba, e.x_fin + 0.15, x)
		else:
			# SEGUNDO PIE: empuja de puntera hasta que la pierna de arriba puede con el peso, se recoge y pisa delante
			var de: Vector3 = _pie[sd]
			de.y = e.canto.y
			var va := lado + e.dir * e.seg + arr
			if x < e.x_suelta:
				bola = de
				# cuanto más atrás se queda, más levanta el talón: la puntera no pierde el suelo
				cab = maxf(0.85 * smoothstep(e.x0, e.x_suelta, x), clampf((x - (de - e.canto).dot(e.dir) - 0.12) * 2.6, 0.0, 0.85))
				_aire[sd] = de
			else:
				de = _aire.get(sd, de)
				var q := clampf((x - e.x_suelta) / maxf(e.x_fin - e.x_suelta, 0.05), 0.0, 1.0)
				# primero se recoge hacia arriba y atrás (libra el canto) y luego pasa adelante
				bola = de.lerp(va, lerpf(pow(q, 1.7), smoothstep(0.0, 1.0, q), 0.35)) - e.dir * 0.07 * sin(PI * minf(q * 2.2, 1.0))
				bola.y = lerpf(de.y, va.y, smoothstep(-0.12, 0.42, q)) + sin(PI * q) * 0.13 - (va.y - de.y) * 0.1269 * (1.0 - smoothstep(0.0, 0.2, q))
				cab = lerpf(0.85, 0.1, smoothstep(0.2, 0.8, q)) - 0.1 * smoothstep(0.75, 1.0, q)
		AtletaEscalera.pisa(h, sd, bola, cab, e.dir, Vector3.UP, w)
