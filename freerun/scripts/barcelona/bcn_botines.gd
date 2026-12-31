class_name BcnBotines
extends Node3D
## BOTINES: cuartos cerrados dentro de los edificios en los que se entra. La puerta se abre al llegar a ella; detrás puede haber un
## cofre… o nada. Junto a la entrada de los edificios con cofre hay una cruz de tiza. Añadidos para jugar: no son reales.
## Los sitios (botines.json: x, y, z, giro, clase, entrada) los busca tools/barcelona/busca_botines.gd.
## Origen de cada cuarto: centro de la puerta, a ras de suelo; +Z sale hacia fuera.

const CLAVE := "bcn_botines"
const FICHERO := "res://assets/barcelona/botines.json"
const MEDIDA := Vector3(1.8, 2.75, 1.6)        # por fuera: ancho, alto, fondo
const HOJA := Vector3(0.96, 2.05, 0.05)
const PREMIO := [0, 40, 80, 200]               # clase 0 = vacío
const NOMBRE := ["", "Botín", "Buen botín", "Botín de oro"]
const COLOR := [Color.WHITE, Color(0.50, 0.33, 0.18), Color(0.16, 0.34, 0.42), Color(0.72, 0.50, 0.12)]

var run: BcnRun
var donde := ""
var cuartos: Array = []                        # {n, hoja, choque, abierta, clase, tapa, luz, ya}

static func sitios(barrio: String) -> Array:
	if not FileAccess.file_exists(FICHERO):
		return []
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FICHERO))
	return d.get(barrio if barrio != "" else "centro", []) if d is Dictionary else []

func monta(r: BcnRun, barrio: String) -> void:
	run = r
	donde = barrio if barrio != "" else "centro"
	var g: Variant = SaveData.records.get(CLAVE, {})
	var ya: Array = ((g if g is Dictionary else {}).get(donde, []) as Array).map(func(x): return int(x))
	var l := sitios(barrio)
	for i in l.size():
		var e: Array = l[i]
		cuartos.append(_cuarto(e, i in ya))
		if int(e[4]) > 0 and (e[5] as Array).size() == 5:
			_cruz(e[5])

func _cuarto(e: Array, ya: bool) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	n.position = Vector3(e[0], e[1], e[2])
	n.rotation.y = e[3]
	var a := MEDIDA.x * 0.5
	var h := MEDIDA.y
	var f := MEDIDA.z
	var p := HOJA.x * 0.5 + 0.02
	var t := 0.1
	BcnTapiados.obra(n, [[[[Vector3(-(a + p) * 0.5, h * 0.5, 0), Vector3(a - p, h, t)], [Vector3((a + p) * 0.5, h * 0.5, 0), Vector3(a - p, h, t)],
		[Vector3(0, (h + HOJA.y + 0.03) * 0.5, 0), Vector3(p * 2.0, h - HOJA.y - 0.03, t)], [Vector3(-a + t * 0.5, h * 0.5, -f * 0.5), Vector3(t, h, f - t)],
		[Vector3(a - t * 0.5, h * 0.5, -f * 0.5), Vector3(t, h, f - t)], [Vector3(0, h - t * 0.5, -f * 0.5), Vector3(MEDIDA.x, t, f)]], "madera_v"]], 40.0)
	# la hoja gira sobre sus goznes; su choque se quita al empezar a abrirse, para no empujar al atleta
	var hoja := Node3D.new()
	n.add_child(hoja)
	hoja.position = Vector3(-HOJA.x * 0.5, 0, 0.02)
	_caja(hoja, Vector3(HOJA.x * 0.5, HOJA.y * 0.5, 0), HOJA, BcnDistrito.material("madera_v"))
	for y: float in [0.35, 1.05, 1.75]:
		_caja(hoja, Vector3(HOJA.x * 0.5, y, 0.035), Vector3(HOJA.x - 0.08, 0.12, 0.03), BcnDistrito.material("madera_v"))
	_caja(hoja, Vector3(HOJA.x - 0.10, 1.02, 0.07), Vector3(0.05, 0.16, 0.05), _liso(Color(0.80, 0.62, 0.25), 0.3))
	var b := StaticBody3D.new()
	b.collision_mask = 0
	b.add_to_group("sin_trepar")
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = HOJA
	cs.shape = s
	cs.position.y = HOJA.y * 0.5
	b.add_child(cs)
	n.add_child(b)
	var d := {"n": n, "hoja": hoja, "choque": b, "abierta": false, "clase": int(e[4]), "tapa": null, "luz": null, "ya": ya}
	if d.clase > 0:
		_cofre(d)
	if ya:
		b.queue_free()
		hoja.rotation.y = -1.9
		d.abierta = true
		if d.tapa:
			d.tapa.rotation.x = -1.7
			d.luz.visible = false
	return d

## Cofre de madera con herrajes; el metal dice de qué clase es
func _cofre(d: Dictionary) -> void:
	var c := Node3D.new()
	d.n.add_child(c)
	c.position = Vector3(0, 0, -MEDIDA.z + 0.42)
	var m := BcnDistrito.material("madera_v")
	var h := _liso(COLOR[d.clase], 0.35, 0.7)
	_caja(c, Vector3(0, 0.19, 0), Vector3(0.80, 0.38, 0.46), m)
	for x: float in [-0.30, 0.30]:
		_caja(c, Vector3(x, 0.19, 0), Vector3(0.07, 0.40, 0.48), h)
	var tapa := Node3D.new()
	c.add_child(tapa)
	tapa.position = Vector3(0, 0.38, -0.23)
	_caja(tapa, Vector3(0, 0.07, 0.23), Vector3(0.82, 0.14, 0.48), m)
	for x: float in [-0.30, 0.30]:
		_caja(tapa, Vector3(x, 0.07, 0.23), Vector3(0.07, 0.16, 0.50), h)
	_caja(tapa, Vector3(0, 0.02, 0.48), Vector3(0.12, 0.14, 0.03), h)
	var luz := _caja(c, Vector3(0, 0.40, 0), Vector3(0.66, 0.07, 0.34), _brilla(Color(1.0, 0.78, 0.30)))      # el montón de monedas
	d.tapa = tapa
	d.luz = luz

static func _liso(c: Color, rug := 0.5, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rug
	m.metallic = metal
	return m

static func _brilla(c: Color) -> StandardMaterial3D:
	var m := _liso(c)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.9
	return m

static func _caja(n: Node3D, pos: Vector3, t: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = t
	bm.material = m
	mi.mesh = bm
	mi.position = pos
	mi.visibility_range_end = 30.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return mi

## Cruz de tiza en la fachada, al lado de una entrada: [x, y, z, normal x, normal z]
func _cruz(q: Array) -> void:
	var n := Node3D.new()
	add_child(n)
	n.position = Vector3(q[0], q[1], q[2])
	n.rotation.y = atan2(q[3], q[4])
	var m := _liso(Color(0.95, 0.93, 0.86), 1.0)
	for g: float in [0.7, -0.85]:
		var c := _caja(n, Vector3.ZERO, Vector3(0.34, 0.035, 0.012), m)
		c.rotation.z = g

func _process(_dt: float) -> void:
	if not is_instance_valid(run) or not is_instance_valid(run.player):
		return
	var pp := run.player.global_position
	for i in cuartos.size():
		var d: Dictionary = cuartos[i]
		if d.ya or pp.distance_squared_to(d.n.global_position) > 16.0:
			continue
		var l: Vector3 = d.n.to_local(pp)
		if not d.abierta and absf(l.y) < 0.9 and l.z > 0.0 and l.z < 1.5 and absf(l.x) < 0.95:
			_abre(d)
		elif d.abierta and d.clase > 0 and absf(l.y) < 0.9 and absf(l.x) < 0.8 and l.z < 0.25 and l.z > -MEDIDA.z:
			_coge(i)
		elif d.abierta and d.clase == 0 and l.z < 0.2 and absf(l.x) < 0.8:
			d.ya = true                          # vacío: se queda abierto hasta salir del barrio
			run.game.ui.popup("Aquí no hay nada…", KitUI.GREY)

func _abre(d: Dictionary) -> void:
	d.abierta = true
	d.choque.queue_free()
	run.interactivo.suena("metal", d.n.global_position, 0.35, 0.6)
	create_tween().tween_property(d.hoja, "rotation:y", -1.9, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _coge(i: int) -> void:
	var d: Dictionary = cuartos[i]
	d.ya = true
	var g: Dictionary = (SaveData.records.get(CLAVE, {}) as Dictionary).duplicate(true) if SaveData.records.get(CLAVE, {}) is Dictionary else {}
	var l: Array = g.get(donde, [])
	l.append(i)
	g[donde] = l
	SaveData.records[CLAVE] = g
	SaveData.add_coins(PREMIO[d.clase])
	SaveData.save()
	run.interactivo.suena("premio", d.n.global_position)
	run.game.ui.popup("%s · +%d monedas" % [NOMBRE[d.clase], PREMIO[d.clase]], KitUI.YEL)
	var t := create_tween()
	t.tween_property(d.tapa, "rotation:x", -1.7, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.5)
	t.tween_property(d.luz, "scale", Vector3.ONE * 0.01, 0.3)
	t.tween_callback(func(): d.luz.visible = false)
