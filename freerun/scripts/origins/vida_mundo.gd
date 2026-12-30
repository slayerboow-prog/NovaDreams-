class_name VidaMundo
extends Node3D
## Lo que hace que un mundo se sienta vivo aunque no haya nadie: polvo, ceniza o nieve flotando alrededor de quien juega,
## bandadas que dan vueltas en el cielo, estandartes que se mueven con el aire, braseros encendidos y chorros de arena o de
## agua que caen. Se cuelga de un mundo (Dimension) y se le pide lo que haga falta.

var _r := RandomNumberGenerator.new()
var _t := 0.0
var _motas: Array = []                  # [{q, p0, f}]  alrededor del jugador
var _caja := Vector3(18, 9, 18)
var _cae := 0.0
var _bandadas: Array = []               # [{c, r, aves: [{n, alas, f, k}], v}]
var _telas: Array = []                  # [{n, f, b}]
var _fuegos: Array = []                 # [{llamas: [q], luz, p, e}]
var _chorros: Array = []                # [{q: [..], p, alto}]

func monta(semilla: int) -> void:
	_r.seed = semilla

func _mota(tam: float, c: Color, suma: bool, cartel := true) -> MeshInstance3D:
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(tam, tam)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if suma else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED if cartel else BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_texture = DimObra.mota()
	m.albedo_color = c
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)
	return q

## Motas en el aire, siempre alrededor de quien juega. `cae`: m/s hacia abajo (negativo: suben, como las pavesas)
func motas(n: int, c: Color, tam := 0.05, caja := Vector3(18, 9, 18), cae := 0.0, suma := true) -> void:
	_caja = caja
	_cae = cae
	for i in n:
		var q := _mota(tam * _r.randf_range(0.6, 1.6), c, suma)
		_motas.append({"q": q, "p0": Vector3(_r.randf(), _r.randf(), _r.randf()), "f": _r.randf() * TAU, "a": c.a})

## Bandada dando vueltas alrededor de un punto
func bandada(c: Vector3, radio: float, n := 9, tono := Color(0.1, 0.1, 0.12), talla := 1.0) -> void:
	var aves := []
	for i in n:
		var a := Node3D.new()
		add_child(a)
		var alas := []
		for s: float in [-1.0, 1.0]:
			var w := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.9, 0.03, 0.34) * talla
			w.mesh = bm
			var sm := StandardMaterial3D.new()
			sm.albedo_color = tono
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			w.material_override = sm
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var piv := Node3D.new()
			a.add_child(piv)
			piv.add_child(w)
			w.position = Vector3(s * 0.45 * talla, 0, 0)
			alas.append(piv)
		aves.append({"n": a, "alas": alas, "f": _r.randf() * TAU, "k": _r.randf_range(0.7, 1.3), "h": _r.randf_range(-0.2, 0.2)})
	_bandadas.append({"c": c, "r": radio, "aves": aves, "v": _r.randf_range(0.10, 0.16) * (1.0 if _r.randf() < 0.5 else -1.0)})

## Estandarte: una tela larga colgada de `p`, que se mueve con el aire
func estandarte(p: Vector3, alto: float, ancho: float, tono: Color, hacia := 0.0) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = hacia
	add_child(n)
	var k := DimObra.new(n)
	k.caja(Vector3(0, -alto * 0.5, 0), Vector3(ancho, alto, 0.03), "tela", false, tono)
	k.caja(Vector3(0, -alto * 0.5, 0.02), Vector3(ancho * 0.12, alto * 0.86, 0.01), "signo", false, DimObra.brillo(Color(1.0, 0.82, 0.45), 0.5))
	k.caja(Vector3(0, 0.05, 0), Vector3(ancho + 0.3, 0.1, 0.1), "madera", false, Color(0.4, 0.3, 0.24))
	k.acaba()
	_telas.append({"n": n, "f": _r.randf() * TAU, "y": hacia})

## Brasero encendido: el cuenco, la llama y su luz, que tiembla
func brasero(o: DimObra, p: Vector3, tono := Color(1.0, 0.6, 0.25), talla := 1.0, pie := "sillar", copa := "basalto") -> void:
	o.cil(p + Vector3(0, 0.45 * talla, 0), 0.16 * talla, 0.9 * talla, pie, true, Basis(), 8, 0.22 * talla)
	o.cil(p + Vector3(0, 1.0 * talla, 0), 0.5 * talla, 0.22 * talla, copa, false, Basis(), 12, 0.3 * talla)
	var llamas := []
	for i in 4:
		llamas.append(_mota(0.9 * talla, Color(tono.r, tono.g, tono.b, 0.7), true))
	var l := OmniLight3D.new()
	l.light_color = tono
	l.light_energy = 2.2
	l.omni_range = 9.0 * talla
	l.position = p + Vector3(0, 1.6 * talla, 0)
	add_child(l)
	if _fuegos.size() % 2 == 0:                    # uno de cada dos crepita (de cerca): no hace falta que suenen todos
		SaltoSonido.en_sitio(l, "amb_fuego", 0.9, 18.0)
	_fuegos.append({"llamas": llamas, "luz": l, "p": p + Vector3(0, 1.15 * talla, 0), "e": 2.2, "s": talla, "f": _r.randf() * TAU})

## Chorro que cae (arena, agua, luz): de `p` hacia abajo
func chorro(p: Vector3, alto: float, ancho: float, tono: Color) -> void:
	var qs := []
	for i in 7:
		var q := _mota(1.0, tono, false, false)
		q.scale = Vector3(ancho, alto / 5.0, 1.0)
		qs.append(q)
	_chorros.append({"q": qs, "p": p, "alto": alto, "a": tono.a})

func vive(dt: float, p: Vector3) -> void:
	_t += dt
	for m: Dictionary in _motas:
		var u: Vector3 = m.p0
		var y := fposmod(u.y - _t * _cae / _caja.y, 1.0)
		var q := Vector3(fposmod(u.x - p.x / _caja.x, 1.0) - 0.5, y - 0.35, fposmod(u.z - p.z / _caja.z, 1.0) - 0.5) * _caja
		q.x += sin(_t * 0.6 + float(m.f)) * 0.35
		q.z += cos(_t * 0.45 + float(m.f) * 1.7) * 0.35
		(m.q as Node3D).position = p + q
		((m.q as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = float(m.a) * (0.55 + 0.45 * sin(_t * 1.3 + float(m.f) * 3.0)) * sin(y * PI)
	for b: Dictionary in _bandadas:
		for a: Dictionary in b.aves:
			var ang := _t * float(b.v) * float(a.k) + float(a.f)
			var r: float = float(b.r) * (0.7 + 0.3 * sin(float(a.f) * 3.0 + _t * 0.07))
			var n: Node3D = a.n
			n.position = (b.c as Vector3) + Vector3(cos(ang) * r, float(a.h) * float(b.r) + sin(_t * 0.3 + float(a.f)) * 2.0, sin(ang) * r)
			n.rotation.y = -ang + (0.0 if float(b.v) > 0.0 else PI)
			n.rotation.z = 0.35 * signf(float(b.v))
			var bate := sin(_t * 5.0 * float(a.k) + float(a.f)) * 0.7
			(a.alas[0] as Node3D).rotation.z = bate
			(a.alas[1] as Node3D).rotation.z = -bate
	for e: Dictionary in _telas:
		var n: Node3D = e.n
		n.rotation = Vector3(sin(_t * 0.9 + float(e.f)) * 0.10 + sin(_t * 2.3 + float(e.f) * 2.0) * 0.03, float(e.y), sin(_t * 0.7 + float(e.f)) * 0.04)
	for f: Dictionary in _fuegos:
		var late := 0.75 + 0.25 * sin(_t * 11.0 + float(f.f)) * sin(_t * 7.3 + float(f.f) * 2.0)
		(f.luz as OmniLight3D).light_energy = float(f.e) * late
		var ll: Array = f.llamas
		for i in ll.size():
			var u := fposmod(_t * 1.6 + i / float(ll.size()) + float(f.f), 1.0)
			var q: MeshInstance3D = ll[i]
			q.position = (f.p as Vector3) + Vector3(sin(u * 9.0 + i) * 0.08, u * 0.9, cos(u * 7.0 + i) * 0.08) * float(f.s)
			q.scale = Vector3.ONE * (1.0 - u * 0.7)
			(q.material_override as StandardMaterial3D).albedo_color.a = (1.0 - u) * 0.75
	for c: Dictionary in _chorros:
		var qs: Array = c.q
		for i in qs.size():
			var u := fposmod(_t * 0.35 + i / float(qs.size()), 1.0)
			var q: MeshInstance3D = qs[i]
			q.position = (c.p as Vector3) + Vector3(0, -u * float(c.alto), 0)
			(q.material_override as StandardMaterial3D).albedo_color.a = float(c.a) * sin(u * PI)
