class_name AtletaMirada
extends SkeletonModifier3D
## Vida en los ojos: parpadeo humano (cada 2–6 s, cierra más deprisa de lo que abre, a veces doble), pequeños saltos de la
## mirada, la vista puesta en el sitio al que va, cejas y boca con vida (respira según el esfuerzo, aprieta en el salto, se
## queja en una caída). Sólo cambia sombreadores: no toca los huesos.

var piel: ShaderMaterial
var ojos: ShaderMaterial
var pestanas: ShaderMaterial
var pelo: ShaderMaterial
var jugador: PlayerController
var fijo := -1.0                 # para las pruebas: parpadeo puesto a mano (0–1)
var gesto_fijo: Variant = null   # para las pruebas y las escenas: [boca, sonrisa, cejas, ceño]
var sitio: Variant = null        # para las escenas: punto del mundo al que mirar
var generico := false            # el atleta de todos: cara por medidas, sin gestos calcados
var cejas: ShaderMaterial
var a_camara := true             # quieto, a ratos mira a la cámara (el compañero no: no es quien juega)
var vuelta := 1.0                # cuánto acompaña la cabeza al mirar a un sitio (el resto lo hacen los ojos)
var parpadeo := 0.0
const REPOSO := 0.09            # el párpado descansa un poco bajado, como en el vídeo
var _h := -1
var _t := -1.6
var _doble := false
var _mira := Vector2.ZERO
var _meta := Vector2.ZERO
var _tm := 0.8
var _az := RandomNumberGenerator.new()

var gesto := [0.0, 0.0, 0.0, 0.0]
var cansancio := 0.0
var _fase := 0.0
var _golpe := 0.0
var _st := -1
var _vy := 0.0
var _resp := 0.0
var _foco := Vector3(0, 0, 1)
var _tf := 0.0
var _cruce := 0.0                     # los dos ojos se juntan hacia lo que miran
var _lejos := 4.0
var _humor := [0.0, 0.0, 0.0]
var _th := 2.0
var _dientes: ShaderMaterial
static var mio: AtletaMirada         # la cara del jugador (los diálogos le hacen hablar)
var habla := BocaHabla.new()
var musculos := CaraMusculos.new()
var dir := MiPersonaje.DIR            # carpeta del personaje: de ahí salen sus dientes, sus gestos y su voz
var con_musculos := false             # el personaje trae el mapa de músculos
var plano := 0.0                      # 0..1: primer plano de cine; la cara se vuelve a la cámara
var labios := Vector4.ZERO            # redondos, arriba, abajo, apretados
var lengua := Vector2.ZERO            # arriba, fuera
var _traga := 6.0
var formas := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var captura := {}                     # pruebas: interpretación grabada, con su propio reloj
var tiempo := 0.0
var _vuelve := Vector3.ZERO
var ladea := Vector3.ZERO        # inclina la cabeza (rascarse): cabeceo, giro, ladeo
var _hs := 0.0
var _cab := Vector3.ZERO
var _mallas: Array[MeshInstance3D] = []

static func crear(sk: Skeleton3D, p: ShaderMaterial, o: ShaderMaterial, e: ShaderMaterial, b: ShaderMaterial = null, de := MiPersonaje.DIR) -> AtletaMirada:
	var h := sk.find_bone("Head")
	if h < 0 or p == null or o == null:
		return null
	var x := AtletaMirada.new()
	x.name = "Mirada"
	x.piel = p
	x.ojos = o
	x.pestanas = e
	x.pelo = b
	x._h = h
	x._az.seed = 7
	x.dir = de
	if ResourceLoader.exists(de + "musculos.png"):
		x.con_musculos = true
		for m: ShaderMaterial in [p, b, e]:
			if m: m.set_shader_parameter("musculos", load(de + "musculos.png"))
	for m: ShaderMaterial in [p, b]:
		if m: m.set_shader_parameter("habla", load(de + "habla.png"))
		if m: m.set_shader_parameter("risa", load(de + "risa.png"))
	sk.add_child(x)
	if ResourceLoader.exists(de + GRITO):      # la voz se carga aquí: cargarla en el instante del primer grito daba un parón
		x._voz = AudioStreamPlayer.new()
		x._voz.stream = load(de + GRITO)
		x.add_child(x._voz)
	x._boca(sk)
	return x

## La cara del atleta de todos: no trae gestos calcados de nadie; boca, párpados, cejas y ojos se mueven por medidas de su
## cabeza (shaders/atleta_cara.gdshaderinc). Habla, parpadea y mira igual que la otra: misma lógica, mismas órdenes.
static func crear_gen(sk: Skeleton3D, p: ShaderMaterial, o: ShaderMaterial, e: ShaderMaterial, c: ShaderMaterial) -> AtletaMirada:
	var h := sk.find_bone("Head")
	if h < 0 or p == null or o == null:
		return null
	var x := AtletaMirada.new()
	x.name = "Mirada"
	x.generico = true
	x.piel = p
	x.ojos = o
	x.pestanas = e
	x.cejas = c
	x._h = h
	x._az.seed = 11
	sk.add_child(x)
	x._boca_gen(sk)
	return x

func _boca_gen(sk: Skeleton3D) -> void:
	var at := BoneAttachment3D.new()
	at.name = "Boca"
	at.bone_name = "Head"
	sk.add_child(at)
	_dientes = ShaderMaterial.new()
	_dientes.shader = load("res://shaders/atleta_dientes.gdshader")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arco := func(x: float) -> float: return 0.1575 - 14.0 * x * x - 6000.0 * x * x * x * x
	for cual in 2:
		var hoja := func(u: float, v: float) -> Vector3:
			var x := lerpf(-0.024, 0.024, u)
			var y := lerpf(1.7625, 1.7512, v) if cual == 0 else lerpf(1.7508, 1.7405, v)
			return Vector3(x, y, arco.call(x) - 0.0015 * cual)
		_red(st, 28, 6, hoja, Vector2(cual, 0), true)
	var len := func(u: float, v: float) -> Vector3:
		var an := (u - 0.5) * PI * 1.25
		var r := 0.0175 * sqrt(maxf(1.0 - pow(maxf(v - 0.45, 0.0) / 0.55, 2.4), 0.0))
		var y := 1.7445 + 0.0055 * cos(an) * pow(maxf(1.0 - pow(v, 5.0), 0.0), 0.5) + 0.0028 * sin((1.0 - v) * PI * 0.6)
		return Vector3(sin(an) * r, y, 0.106 + 0.044 * v)
	_red(st, 12, 12, len, Vector2(2, 0), true)
	var fon := func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var r := sqrt(maxf(1.0 - v * v, 0.0))
		return Vector3(cos(a) * 0.029 * r, 1.748 + sin(a) * 0.024 * r, 0.143 - 0.050 * v)
	_red(st, 16, 4, fon, Vector2(3, 0), false)
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _dientes
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = sk.get_bone_global_rest(_h).affine_inverse()
	mi.visible = false
	at.add_child(mi)
	_mallas.append(mi)

func capas(c: int) -> void:
	for m in _mallas:
		m.layers |= c

## Dice una frase (dura: segundos; 0 = a ritmo normal)
func decir(texto: String, dura := 0.0) -> void:
	habla.decir(texto, dura)

## Dentro de la boca, en medidas de reposo y pegado al hueso de la cabeza: dientes de uno en uno, encías, lengua y fondo
func _boca(sk: Skeleton3D) -> void:
	var at := BoneAttachment3D.new()
	at.name = "Boca"
	at.bone_name = "Head"
	sk.add_child(at)
	_dientes = ShaderMaterial.new()
	_dientes.shader = load(dir + "shaders/atleta_dientes.gdshader")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	# dientes calcados de una foto riendo: una lámina curva por fila; el color, el contorno y el bulto de cada pieza vienen en la textura
	_dientes.set_shader_parameter("piezas", load(dir + "dientes.png"))
	_dientes.set_shader_parameter("bulto", load(dir + "dientes_h.png"))
	var arco := func(x: float) -> float: return 0.1592 - 12.0 * x * x - 9000.0 * x * x * x * x
	for cual in 2:
		var hoja := func(u: float, v: float) -> Vector3:
			var x := lerpf(-0.02931, 0.01930, u)
			return Vector3(x, lerpf(1.76773, 1.74105, v) + 0.0010 * cual + 0.0006 * (1.0 - pow((x + 0.00288) / 0.03075, 2.0)), arco.call(x - (-0.00288)) - 0.0026 * cual)
		_red(st, 72, 36, hoja, Vector2(0, cual), true)
	var len := func(u: float, v: float) -> Vector3:      # lengua: ancha, con surco y punta redonda
		var an := (u - 0.5) * PI * 1.25
		var r := 0.0185 * sqrt(maxf(1.0 - pow(maxf(v - 0.45, 0.0) / 0.55, 2.4), 0.0))
		# un lomo con cuerpo: los lados bajan hasta el suelo de la boca, así al abrir se ve una lengua entera y no una lámina
		var y := 1.7462 + (0.0060 - 0.0150 * (1.0 - cos(an))) * pow(maxf(1.0 - pow(v, 5.0), 0.0), 0.5) - 0.0012 * exp(-pow((u - 0.5) / 0.07, 2.0)) * (1.0 - v) + 0.0030 * sin((1.0 - v) * PI * 0.6)
		return Vector3(sin(an) * r + 0.0005, y, 0.106 + 0.0400 * v)      # la punta queda por detrás de los dientes de abajo
	_red(st, 14, 16, len, Vector2(2, 0.85), true)
	var fon := func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var r := sqrt(maxf(1.0 - v * v, 0.0))
		return Vector3(cos(a) * 0.031 * r, 1.744 + sin(a) * 0.027 * r, 0.146 - 0.050 * v)
	_red(st, 20, 5, fon, Vector2(3, 0.45), false)
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _dientes
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = sk.get_bone_global_rest(_h).affine_inverse()
	mi.visible = false
	at.add_child(mi)
	_mallas.append(mi)

func _red(st: SurfaceTool, nu: int, nv: int, f: Callable, t: Vector2, vuelta: bool) -> void:
	for i in nu:
		for k in nv:
			var c: Array = [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]] if not vuelta else [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]
			for q: Array in c:
				var uv := Vector2(float(i + q[0]) / nu, float(k + q[1]) / nv)
				st.set_uv(uv)
				st.set_uv2(t)
				st.add_vertex(f.call(uv.x, uv.y))

func _process_modification() -> void:
	var sk := get_skeleton()
	var dt := minf(get_process_delta_time(), 0.05)
	if sk == null or dt <= 0.0:
		return
	# al hablar la cabeza acompaña: asiente en las sílabas fuertes y se ladea despacio
	var hab := habla.habla()
	_cab = _cab.lerp(Vector3(0.050 * habla.acento, 0.045 * sin(tiempo * 1.1), 0.030 * sin(tiempo * 0.7 + 2.0)) if hab else Vector3.ZERO, 1.0 - exp(-dt * (9.0 if hab else 4.0)))
	# en una conversación la cabeza se vuelve hacia la otra persona (los ojos hacen el resto)
	var qu := Vector3.ZERO
	var cam_ := get_viewport().get_camera_3d()
	var foco: Variant = cam_.global_position if cam_ and plano > 0.02 else sitio
	if foco != null:
		var dq := sk.get_bone_global_pose(_h) * sk.get_bone_global_rest(_h).affine_inverse()
		var lq := (sk.global_transform.basis.orthonormalized() * dq.basis.orthonormalized()).inverse() * ((foco as Vector3) - sk.global_transform * (dq * Vector3(0, 1.826, 0.13)))
		qu = Vector3(clampf(-atan2(lq.y, Vector2(lq.x, lq.z).length()), -0.28, 0.28) * 0.6, clampf(atan2(lq.x, lq.z), -0.75, 0.75) * 0.88, 0) * vuelta
		if plano > 0.02: qu = Vector3(clampf(-atan2(lq.y, Vector2(lq.x, lq.z).length()), -0.85, 0.5) * 0.85, clampf(atan2(lq.x, lq.z), -0.95, 0.95) * 0.85, 0) * plano
	_vuelve = _vuelve.lerp(qu + ladea + musculos.cabeza + _emo_cab, 1.0 - exp(-dt * (16.0 if plano > 0.02 else 5.0)))
	_cab += _vuelve
	if _cab.length_squared() > 1e-7:
		var gl := sk.get_bone_global_pose(_h)
		var rs := (gl.basis * sk.get_bone_global_rest(_h).basis.inverse()).orthonormalized()
		sk.set_bone_global_pose(_h, Transform3D(rs * Basis.from_euler(_cab) * rs.inverse() * gl.basis, gl.origin))
	_cab -= _vuelve
	var de := sk.get_bone_global_pose(_h) * sk.get_bone_global_rest(_h).affine_inverse()      # reposo → fotograma
	var giro := de.basis.orthonormalized()
	var mundo := sk.global_transform.basis.orthonormalized() * giro
	if captura.is_empty(): tiempo += dt
	_gestos(dt)
	if con_musculos and gesto_fijo == null and captura.is_empty(): _tira(dt)
	_mirar(dt, mundo, sk.global_transform * (de * Vector3(0, 1.826, 0.13)))
	_parpadea(dt)
	var g: Array = gesto_fijo if gesto_fijo != null else gesto
	if g.size() > 4:
		labios = Vector4(g[4], g[5], g[6], g[7])
		lengua = Vector2(g[8], g[9])
	var cara := Vector3(g[1], g[2], g[3])
	if not captura.is_empty():      # calca una grabación
		var x := clampf(tiempo * 30.0, 0.0, captura.c.size() - 1.001)
		var i := int(x)
		var f := x - i
		for k in 6: formas[k] = lerpf(captura.c[i][k], captura.c[i + 1][k], f)
		var cj := lerpf(captura.ceja[i], captura.ceja[i + 1], f)
		cara = Vector3(0, clampf(cj, -0.3, 1.4), 0) if sitio == null else Vector3(0, clampf(cj * 1.2 + 0.85 * _enf, -0.3, 1.3), clampf(0.42 * sin(tiempo * 1.45 + 0.6) - 0.5 * _enf, 0.0, 0.5))
		parpadeo = maxf(smoothstep(0.45, 0.75, lerpf(captura.par[i], captura.par[i + 1], f)), clampf(lerpf(captura.abre[i], captura.abre[i + 1], f) * 1.02 + 0.09 * smoothstep(0.7, 0.92, lerpf(captura.abre[i], captura.abre[i + 1], f)), 0.0, 1.03))
		if sitio == null: _mira = Vector2(lerpf(captura.mx[i], captura.mx[i + 1], f) * 0.007, clampf(lerpf(captura.my[i], captura.my[i + 1], f) + 0.40, -1.0, 1.0) * 0.004)
		else: _viva(dt)
		labios = Vector4.ZERO
		lengua = Vector2(0.15, 0.0)
		_tapa_dientes()
	elif not (habla.habla() and gesto_fijo == null):
		for k in 6: formas[k] = BocaHabla.ABRE[k] * float(g[0]) * 1.2 + BocaHabla.SONRIE[k] * float(g[1]) + BocaHabla.MORRO[k] * labios.x * 0.8
	# emoción pedida por una escena: se suma a lo que la cara ya hace (también mientras habla) y entra y sale poco a poco
	_emo = _emo.lerp(_emo_meta, 1.0 - exp(-dt * 5.0))
	_emo_cab = _emo_cab.lerp(_emo_cab_meta, 1.0 - exp(-dt * 4.0))
	_emo_ojo = lerpf(_emo_ojo, _emo_ojo_meta, 1.0 - exp(-dt * 7.0))
	_emo2 = _emo2.lerp(_emo2_meta, 1.0 - exp(-dt * 5.0))
	var abre_ojo := clampf(-_emo_ojo / 0.09, 0.0, 1.4) * (1.0 - parpadeo)
	var emo_f := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	if captura.is_empty() and _emo.length_squared() > 0.00001:
		var con_m := con_musculos and gesto_fijo == null      # con músculos la mandíbula la abre la expresión, y la sonrisa pide menos (si no, la boca se rasga)
		for k in 6:
			emo_f[k] = BocaHabla.SONRIE[k] * _emo.x * (0.10 if con_m else 1.0) + BocaHabla.ABRE[k] * _emo.w * (0.0 if con_m else 1.0)
			formas[k] += emo_f[k]
		if not (con_musculos and gesto_fijo == null):      # con músculos, la ceja y el ceño los llevan ellos (ver _tira)
			cara.y = clampf(cara.y + _emo.y, -0.3, 1.4)
			cara.z = clampf(cara.z + _emo.z, 0.0, 1.0)
	var boca := 0.0
	for k in 6: boca += formas[k] * BocaHabla.MENTON[k]
	boca = clampf(boca, 0.0, 1.0)
	var hueco := 0.0
	var son := 0.0      # cuánto sonríe: proyección sobre la forma de sonreír
	for k in 6: son += formas[k] * BocaHabla.SONRIE[k] / 1.98
	for k in 6: hueco += formas[k] * BocaHabla.HUECO[k]
	cara.z = maxf(cara.z, clampf(son * 1.9, 0.0, 1.0) * 0.30)      # al sonreír de verdad la ceja se asienta
	# en reposo los labios se tocan (la malla los junta unos 4 mm): al abrir se devuelve ese recorrido, para que la boca abra lo que abre la real
	var suelta := smoothstep(0.6, 5.0, hueco)
	var cam := get_viewport().get_camera_3d()
	var lejos := cam != null and cam.global_position.distance_to(sk.global_transform * de.origin + mundo * Vector3(0, 1.8, 0)) > 9.0
	var alza := clampf(_mira.y / 0.0042, -1.0, 0.7) * 0.085 - 0.095 * smoothstep(0.0016, 0.0040, -_mira.y)
	var baja := smoothstep(0.0012, 0.0040, -_mira.y) * (1.0 - parpadeo)      # y el de abajo cede: visto desde abajo hace su curva      # el párpado de arriba acompaña al ojo, lo medido en las fotos
	var par := clampf(0.075 * smoothstep(0.3, 1.0, son * 1.9) * (1.0 - parpadeo) + REPOSO - alza + (1.0 - REPOSO + alza) * parpadeo, 0.0, 1.03)
	par = clampf(par + _emo_ojo * (1.0 - parpadeo), 0.0, 1.03)      # la emoción abre o entorna los ojos
	var a := de.affine_inverse()
	ojos.set_shader_parameter("mirada", _mira)
	ojos.set_shader_parameter("cruce", _cruce)
	ojos.set_shader_parameter("abajo", de.basis * Vector3.DOWN)
	ojos.set_shader_parameter("frente", de.basis * Vector3.BACK)
	ojos.set_shader_parameter("parpadeo", par)
	var mu := musculos.activos() if con_musculos and not lejos and captura.is_empty() else PackedVector3Array()
	var mk := 1.0 if not mu.is_empty() else 0.0
	for m: ShaderMaterial in [piel, pestanas, pelo]:
		if m == null:
			continue
		if m != pelo:
			m.set_shader_parameter("parpadeo", par)
			m.set_shader_parameter("baja", baja)
			m.set_shader_parameter("abajo", de.basis * Vector3.DOWN)
			m.set_shader_parameter("frente", de.basis * Vector3.BACK)
			m.set_shader_parameter("pomulo", clampf(son * 1.9, 0.0, 1.15))
		if con_musculos:
			m.set_shader_parameter("mus_n", mu.size())
			m.set_shader_parameter("fiera", musculos.fiera)
			if not mu.is_empty(): m.set_shader_parameter("mus", mu)
		if m == pestanas:      # las cejas en 3D van con la piel
			m.set_shader_parameter("a_reposo", a)
			m.set_shader_parameter("de_reposo", de)
			m.set_shader_parameter("cara", cara)
			m.set_shader_parameter("hay_cara", 0.0 if lejos else 1.0)
			m.set_shader_parameter("suelta", suelta)
		if m != pestanas:
			m.set_shader_parameter("a_reposo", a)
			m.set_shader_parameter("de_reposo", de)
			m.set_shader_parameter("separados", smoothstep(0.8, 4.0, hueco))
			m.set_shader_parameter("hay_cara", 0.0 if lejos else 1.0)
			m.set_shader_parameter("forma_a", Vector4(formas[0], formas[1], formas[2], formas[3]))
			m.set_shader_parameter("forma_b", Vector2(formas[4], formas[5]))
			m.set_shader_parameter("cara", cara)
			if m == piel: m.set_shader_parameter("arruga", Vector3(clampf(maxf(son * 1.9, mk * maxf(musculos.fuerza("nasal"), musculos.fuerza("cigomatico")) * 0.9), 0.0, 1.2), clampf(maxf(cara.y, mk * maxf(musculos.fuerza("frontal"), musculos.fuerza("frontal_dentro"))), 0.0, 1.2), clampf(maxf(cara.z, mk * maxf(musculos.fuerza("corrugador"), musculos.fuerza("procer")) * 1.15), 0.0, 1.2)))
			m.set_shader_parameter("labios", labios)
			m.set_shader_parameter("suelta", suelta)
			m.set_shader_parameter("pomulo", clampf(son * 1.9, 0.0, 1.15))
	if generico:
		var morro := 0.0
		for k in 6: morro += formas[k] * BocaHabla.MORRO[k] / 1.40
		var gg := Vector4(clampf(hueco, 0.0, 26.0), clampf(son * 1.9, 0.0, 1.2), clampf(maxf(morro, labios.x), 0.0, 1.2), labios.w)
		for m: ShaderMaterial in [piel, pestanas, cejas, ojos]:
			if m == null: continue
			m.set_shader_parameter("a_reposo", a)
			m.set_shader_parameter("de_reposo", de)
			m.set_shader_parameter("hay_cara", 0.0 if lejos else 1.0)
			m.set_shader_parameter("parpadeo", par)
			m.set_shader_parameter("cara", cara)
			m.set_shader_parameter("cara2", _emo2)
			m.set_shader_parameter("abre_ojo", abre_ojo)
			m.set_shader_parameter("gen", gg)
	var abre := not lejos
	for m in _mallas:
		m.visible = abre
	if abre:
		_dientes.set_shader_parameter("boca", boca)
		_dientes.set_shader_parameter("fiera", musculos.fiera if con_musculos else Vector2.ZERO)
		var ri := maxf(smoothstep(0.30, 0.80, son * 1.9), _emo2.w if generico else 0.0)
		# la fila de abajo va con la mandíbula en cuanto los labios se separan de verdad (no sólo al gritar): si no, queda la lengua flotando sobre un hueco negro. En su vídeo, al reír con ganas se le ven las dos filas
		_dientes.set_shader_parameter("grito", maxf(smoothstep(0.55, 0.95, float(g[0])), smoothstep(5.0, 12.0, hueco) * (1.0 - ri)) if con_musculos else 0.0)
		_dientes.set_shader_parameter("risa", ri)
		_dientes.set_shader_parameter("hueco", clampf(hueco, 0.0, 25.0))
		_dientes.set_shader_parameter("lengua", lengua)
	for k in 6: formas[k] -= emo_f[k]

## EMOCIÓN PARA LAS ESCENAS (las de la lámina de expresiones del personaje): neutro, alegre, feliz, risa, enojado, furia, triste, muy_triste,
## sorprendido, atonito, con_miedo, terror, determinado, confiado, soberbio, confundido, pensativo, sospechoso, avergonzado, timido,
## frustrado, cansado, dolor, desmayo, alivio. Fuerza 0–1,5. No pisa el habla ni el parpadeo: se suma. Devuelve false si el nombre no existe.
const EMOCIONES := {      # [sonrisa, cejas arriba, ceño, boca abierta] · expresión de músculos y su fuerza · cabeza [cabeceo (+ abajo), giro, ladeo] · ojos (− muy abiertos, + cerrados)
	"neutro": [Vector4(0.0, 0.0, 0.0, 0.0), "", 0.0, Vector3.ZERO, 0.0],
	"alegre": [Vector4(0.80, 0.20, 0.0, 0.10), "sonrisa", 0.85, Vector3(-0.03, 0.0, 0.03), 0.08],
	"feliz": [Vector4(1.10, 0.30, 0.0, 0.34), "risa", 0.8, Vector3(-0.07, 0.0, 0.05), 0.14],
	"risa": [Vector4(1.20, 0.25, 0.0, 0.72), "risa", 1.0, Vector3(-0.30, 0.05, 0.14), 0.80],
	"enojado": [Vector4(-0.2, -0.30, 1.0, 0.0), "rabia", 1.0, Vector3(0.10, 0.0, 0.0), 0.14],
	"furia": [Vector4(0.0, -0.30, 1.0, 0.95), "grito_a", 0.9, Vector3(0.04, 0.0, 0.0), 0.30],
	"triste": [Vector4(0.0, 0.10, 0.35, 0.0), "tristeza", 1.35, Vector3(0.30, 0.05, 0.06), 0.38],
	"muy_triste": [Vector4(0.0, 0.10, 0.45, 0.10), "tristeza", 1.5, Vector3(0.44, 0.06, 0.08), 0.62],
	"sorprendido": [Vector4(0.0, 1.40, 0.0, 0.62), "sorpresa", 1.3, Vector3(-0.08, 0.0, 0.0), -0.09],
	"atonito": [Vector4(0.0, 1.40, 0.0, 0.90), "sorpresa", 1.5, Vector3(-0.05, 0.0, 0.0), -0.125],
	"con_miedo": [Vector4(0.0, 0.70, 0.30, 0.42), "miedo", 1.3, Vector3(-0.06, 0.10, -0.05), -0.09],
	"terror": [Vector4(0.0, 0.90, 0.20, 1.0), "miedo", 1.5, Vector3(-0.12, 0.0, 0.0), -0.125],
	"determinado": [Vector4(0.0, -0.20, 0.90, 0.0), "concentrado", 1.1, Vector3(0.22, 0.0, 0.0), 0.14],
	"confiado": [Vector4(0.30, 0.10, 0.0, 0.0), "sonrisa", 0.7, Vector3(-0.22, 0.0, 0.0), 0.20],
	"soberbio": [Vector4(-0.10, 0.35, 0.10, 0.0), "desprecio", 1.3, Vector3(-0.30, 0.06, 0.0), 0.32],
	"confundido": [Vector4(0.0, 0.35, 0.45, 0.06), "duda", 1.3, Vector3(0.0, 0.05, 0.14), 0.08],
	"pensativo": [Vector4(-0.10, 0.20, 0.55, 0.0), "duda", 0.9, Vector3(0.12, 0.14, 0.10), 0.18],
	"sospechoso": [Vector4(-0.20, 0.0, 0.80, 0.0), "duda", 1.1, Vector3(0.06, 0.24, 0.0), 0.34],
	"avergonzado": [Vector4(-0.15, 0.30, 0.20, 0.0), "tristeza", 0.7, Vector3(0.46, 0.0, 0.0), 0.55],
	"timido": [Vector4(0.18, 0.30, 0.0, 0.0), "tristeza", 0.4, Vector3(0.38, 0.20, 0.06), 0.42],
	"frustrado": [Vector4(0.0, 0.0, 0.95, 0.10), "dolor", 0.7, Vector3(0.36, 0.0, 0.10), 0.85],
	"cansado": [Vector4(-0.10, 0.20, 0.10, 0.14), "alivio", 0.8, Vector3(0.10, 0.0, 0.16), 0.58],
	"dolor": [Vector4(0.25, 0.0, 1.0, 0.40), "dolor", 1.2, Vector3(0.12, 0.0, 0.10), 0.78],
	"desmayo": [Vector4(0.0, 0.30, 0.0, 0.28), "alivio", 0.6, Vector3(-0.36, 0.0, 0.18), 0.95],
	"mirando_arriba": [Vector4(0.0, 0.25, 0.0, 0.0), "", 0.0, Vector3(-0.62, 0.0, 0.0), 0.0],
	"mirando_movil_izq": [Vector4(0.0, 0.0, 0.0, 0.0), "", 0.0, Vector3(0.30, 0.45, 0.0), 0.0],
	"mirando_movil_der": [Vector4(0.0, 0.0, 0.0, 0.0), "", 0.0, Vector3(0.30, -0.45, 0.0), 0.0],
	"mirando_abajo": [Vector4(0.0, 0.0, 0.0, 0.0), "", 0.0, Vector3(0.42, 0.0, 0.0), 0.0],
	"mirando_lado": [Vector4(0.0, 0.0, 0.0, 0.0), "", 0.0, Vector3(0.0, 0.62, 0.0), 0.0],
	"alivio": [Vector4(0.50, 0.45, 0.0, 0.14), "alivio", 1.3, Vector3(-0.05, 0.0, 0.06), 0.28]}
const EMO2 := {      # atleta común: [comisuras abajo, cejas arriba por dentro, una ceja arriba y otra abajo, labio de arriba sube]
	"alegre": Vector4(0.0, 0.0, 0.0, 0.45), "feliz": Vector4(0.0, 0.0, 0.0, 0.95), "risa": Vector4(0.0, 0.0, 0.0, 1.0),
	"enojado": Vector4(0.75, 0.0, 0.0, 0.35), "furia": Vector4(0.25, 0.0, 0.0, 1.0),
	"triste": Vector4(1.0, 0.95, 0.0, 0.0), "muy_triste": Vector4(1.2, 1.15, 0.0, 0.0),
	"sorprendido": Vector4(0.0, 0.30, 0.0, 0.0), "atonito": Vector4(0.10, 0.35, 0.0, 0.0),
	"con_miedo": Vector4(0.55, 1.0, 0.0, 0.25), "terror": Vector4(0.50, 1.15, 0.0, 0.55),
	"determinado": Vector4(0.35, 0.0, 0.0, 0.0), "confiado": Vector4(0.0, 0.0, 0.45, 0.15), "soberbio": Vector4(0.55, 0.0, 0.75, 0.0),
	"confundido": Vector4(0.30, 0.25, 1.0, 0.0), "pensativo": Vector4(0.25, 0.0, 0.55, 0.0), "sospechoso": Vector4(0.45, 0.0, 0.90, 0.0),
	"avergonzado": Vector4(0.40, 0.75, 0.0, 0.0), "timido": Vector4(0.0, 0.60, 0.0, 0.0), "frustrado": Vector4(0.90, 0.20, 0.0, 0.40),
	"cansado": Vector4(0.50, 0.55, 0.0, 0.0), "dolor": Vector4(0.60, 0.50, 0.0, 0.95), "desmayo": Vector4(0.20, 0.30, 0.0, 0.0), "alivio": Vector4(0.0, 0.35, 0.0, 0.20)}
const EMO_ALIAS := {"alegria": "feliz", "sorpresa": "sorprendido", "miedo": "con_miedo", "enfado": "enojado", "tristeza": "triste", "duda": "confundido", "determinacion": "determinado"}
var _emo_cab := Vector3.ZERO
var _emo_cab_meta := Vector3.ZERO
var _emo_ojo := 0.0
var _emo_ojo_meta := 0.0
var _emo_mus := ""
var _emo_mf := 0.0
var _emo := Vector4.ZERO
var _emo2 := Vector4.ZERO           # atleta común: comisuras abajo · cejas arriba por dentro · ceja suelta · labio de arriba (enseña dientes)
var _emo2_meta := Vector4.ZERO
var _emo_meta := Vector4.ZERO
func emocion(nombre: String, fuerza := 1.0) -> bool:
	nombre = String(EMO_ALIAS.get(nombre, nombre))
	if not EMOCIONES.has(nombre):
		return false
	var f := clampf(fuerza, 0.0, 1.5)
	_emo_meta = (EMOCIONES[nombre][0] as Vector4) * f
	_emo_mus = String(EMOCIONES[nombre][1])
	_emo2_meta = (EMO2.get(nombre, Vector4.ZERO) as Vector4) * minf(f, 1.25)
	_emo_mf = float(EMOCIONES[nombre][2]) * f
	_emo_cab_meta = (EMOCIONES[nombre][3] as Vector3) * minf(f, 1.2)
	_emo_ojo_meta = float(EMOCIONES[nombre][4]) * minf(f, 1.2) * (0.6 if con_musculos else 1.0)      # con músculos parte del párpado ya lo lleva la expresión
	return true

func _parpadea(dt: float) -> void:
	_t += dt
	var p := 0.0
	if _t >= 0.0:      # cierra en 0,07 s, un instante cerrado, abre en 0,16 s
		p = smoothstep(0.0, 0.07, _t) * (1.0 - smoothstep(0.10, 0.26, _t))
		if _t > 0.27:
			_doble = not _doble and _az.randf() < 0.14
			_t = -0.10 if _doble else -_az.randf_range(1.9, 5.6)
	# el párpado acompaña a la mirada y se entorna con el esfuerzo
	p = maxf(p, float(gesto[3]) * 0.22 + maxf(float(gesto[1]), 0.0) * 0.36 + _golpe * 0.75 + (_entorna if not con_musculos or gesto_fijo != null else 0.0) + musculos.par)
	parpadeo = fijo if fijo >= 0.0 else p

## Qué cara pone: según lo que está haciendo y lo cansado que va
## conversación: mira a los ojos de quien escucha; de vez en cuando aparta la vista un instante para pensar y vuelve.
## Las cejas suben en las palabras fuertes y se fruncen al concretar; los párpados siguen a la ceja
var _pie := 0.0               # apertura media reciente de la boca
var _enf := 0.0               # énfasis de la palabra (0-1)
var _pie0 := 0.0
var _duda := 0.0
var _duda_t := 2.6
var _enf_v := 0.0
func _viva(dt: float) -> void:
	var ab := 0.0
	for k in 6: ab += formas[k] * BocaHabla.MENTON[k]
	_enf_v = maxf(_enf_v - dt * 2.4, clampf((ab - _pie) * 3.4, 0.0, 1.0))
	_pie = lerpf(_pie, ab, 1.0 - exp(-dt * 2.2))
	_enf = lerpf(_enf, _enf_v, 1.0 - exp(-dt * 13.0))
	parpadeo = maxf(smoothstep(0.55, 0.9, parpadeo), 0.0) if parpadeo > 0.55 else parpadeo * 0.25
	parpadeo = maxf(parpadeo, _parp_vivo())

func _parp_vivo() -> float:
	return smoothstep(0.0, 0.07, _t) * (1.0 - smoothstep(0.10, 0.26, _t)) if _t >= 0.0 else 0.0

## al hablar el labio de arriba tapa casi todos los dientes: se quita la sonrisa sobrante y se baja un poco
func _tapa_dientes() -> void:
	var sx := 0.0
	for k in 6: sx += formas[k] * BocaHabla.SONRIE[k] / 1.98
	var sobra := maxf(sx + 0.02, 0.0)
	for k in 6: formas[k] = (formas[k] - BocaHabla.SONRIE[k] * sobra) * 0.94
	labios.y = -0.62

## esfuerzo de cada salto o truco: aprieta labios y ceño al batir, dientes apretados en el giro, abre los ojos buscando el suelo y suelta el aire al caer
var _esf_t := 9.0             # segundos desde el impulso
var _esf_f := 0.0             # cuánto esfuerzo (0-1)
var _esf_m := 0               # manera de esforzarse, para no repetir cara
var _cae_t := 9.0             # segundos desde la recepción
var _cae_f := 0.0
var _entorna := 0.0

## Los gestos del juego, hechos con músculos: cada estado tira de los suyos y la mandíbula, el párpado y los labios los acompañan
func _tira(dt: float) -> void:
	var m := musculos
	if not m.fijo:
		var ga := _ga
		var n := {}
		if ga.x > 0.0:
			n["concentrado"] = ga.x * (1.0 - ga.w) * (1.0 - ga.y - ga.z)
			n["aprieta"] = ga.x * ga.w * (1.0 - ga.y - ga.z)
			n["grito_i"] = ga.x * ga.z
			n["grito_a"] = ga.x * ga.y
		else:
			n["concentrado"] = clampf(float(gesto[3]), 0.0, 1.0) * 0.75
			n["sorpresa"] = clampf(float(gesto[2]), 0.0, 1.0) * 0.55
			if _golpe > 0.05: n["dolor"] = _golpe
			elif jugador and is_instance_valid(jugador):
				var S := PlayerController.State
				if jugador.state in [S.CLIMB_UP, S.WALLCLIMB]: n["esfuerzo"] = 0.7
				elif _esf_t < 0.9 and _esf_m == 2: n["grito"] = 0.6 * smoothstep(0.08, 0.20, _esf_t) * (1.0 - smoothstep(0.45, 0.85, _esf_t)) * _esf_f
		if _emo_mus != "":      # la emoción de la escena manda sobre los gestos sueltos del juego
			for k: String in n: n[k] = float(n[k]) * 0.25
			n[_emo_mus] = float(n.get(_emo_mus, 0.0)) + _emo_mf
		m.meta = n
		m._x = 1.0
	m.paso(dt)
	if m.di != "":
		decir(m.di)
		m.di = ""
	if m.parpadea:
		m.parpadea = false
		_t = 0.0
	if m.fijo:
		gesto = [m.boca, m.son, 0.0, 0.0]
		if not habla.habla(): labios = m.labios
	else:
		gesto[0] = maxf(float(gesto[0]), m.boca)
		gesto[1] = maxf(float(gesto[1]), m.son * 0.5)      # la sonrisa de la expresión también cuenta fuera del cine (antes se perdía: «alegre» no sonreía)
		labios = Vector4(maxf(labios.x, m.labios.x), maxf(labios.y, m.labios.y), maxf(labios.z, m.labios.z), maxf(labios.w, m.labios.w * (1.0 - smoothstep(0.04, 0.2, float(gesto[0])))))
	gesto[2] = float(gesto[2]) * 0.2      # la ceja y el ceño ya los llevan los músculos
	gesto[3] = float(gesto[3]) * 0.2

## Secuencia de cine escrita en un archivo (assets/cinematicas/*.json)
func actua(ruta: String) -> void:
	musculos.actua(CaraMusculos.lee(ruta))

func _gestos(dt: float) -> void:
	var boca := 0.0
	var son := 0.0
	var cej := 0.0
	var cen := 0.0
	var vel := 0.0
	if jugador and is_instance_valid(jugador):
		var S := PlayerController.State
		var st := jugador.state
		vel = jugador.speed()
		if st != _st:
			if st == S.GROUND and _vy < -7.0: _golpe = clampf((-_vy - 6.0) / 8.0, 0.2, 0.8)
			if st == S.CRASH: _golpe = 1.0
			if st in [S.AIR, S.VAULT, S.SKILL, S.CLIMB_UP] and _st == S.GROUND: _resp = 1.0      # suelta el aire al impulsarse
			if _st in [S.GROUND, S.WALLRUN, S.HANG, S.WALLCLIMB, S.SLIDE, S.ROLL] and st in [S.AIR, S.VAULT, S.SKILL, S.CLIMB_UP, S.WALLRUN, S.WALLCLIMB]:
				_esf_t = 0.0
				_esf_m = 2 if st == S.AIR else (_esf_m + 1 + _az.randi() % 2) % 3      # al saltar, grito
				_esf_f = clampf(0.55 + 0.06 * maxf(jugador.velocity.y, 0.0), 0.5, 1.0) if st == S.AIR else (0.9 if st in [S.CLIMB_UP, S.SKILL] else 0.7)
			if st in [S.GROUND, S.ROLL] and _st in [S.AIR, S.VAULT, S.SKILL]:
				_cae_t = 0.0
				_cae_f = clampf(0.25 - _vy * 0.09, 0.3, 1.0)
			_st = st
		_vy = jugador.velocity.y
		cansancio = move_toward(cansancio, clampf((vel - 3.0) / 6.0, 0.0, 1.0), dt * (0.10 if vel > 3.0 else 0.06))
		match st:
			S.GROUND:
				cen = 0.45 * smoothstep(4.0, 8.5, vel)
				son = 0.18 * smoothstep(5.5, 9.0, vel)
			S.AIR:
				cen = 0.40
				var cae := smoothstep(6.0, 13.0, -_vy)
				cej = 0.9 * cae
				cen *= 1.0 - cae
				boca = 0.42 * cae
			S.SKILL, S.VAULT, S.WALLRUN, S.SLIDE, S.ROLL:
				cen = 0.55
				son = 0.15
			S.HANG:
				cen = 0.35
				cej = 0.25
			S.CLIMB_UP, S.WALLCLIMB:
				cen = 0.8
				son = 0.45
				boca = 0.10
			S.CRASH:
				cen = 1.0
				son = 0.6
				boca = 0.45
	else:
		cansancio = move_toward(cansancio, 0.0, dt * 0.06)
	var mor := 0.0
	var aprieta := 0.0
	var ent := 0.0
	_esf_t += dt
	_cae_t += dt
	var gira: bool = jugador != null and is_instance_valid(jugador) and jugador.state in [PlayerController.State.AIR, PlayerController.State.SKILL] and jugador.tricks.active
	if gira: _esf_f = maxf(_esf_f, 0.9)
	if _esf_t < 0.9 or gira:
		var bate := (1.0 - smoothstep(0.10, 0.26, _esf_t)) * _esf_f                                          # batida: labios apretados
		var fuerza := smoothstep(0.08, 0.20, _esf_t) * (1.0 if gira else 1.0 - smoothstep(0.45, 0.85, _esf_t)) * _esf_f      # el tirón
		var busca := smoothstep(0.0, 5.0, -_vy) if gira else 0.0                                            # ya baja: mira al suelo
		cen = maxf(cen, bate + fuerza * lerpf(0.95, 0.45, busca))
		cej = maxf(cej, 0.55 * busca)
		aprieta = bate * 0.9
		ent = maxf(bate * 0.30, fuerza * 0.34 * (1.0 - busca))
		match _esf_m:
			0: son = maxf(son, fuerza * 0.62 * (1.0 - 0.6 * busca)); boca = maxf(boca, fuerza * 0.05)      # aprieta los dientes
			1: mor = fuerza * 0.65; boca = maxf(boca, fuerza * 0.12)                                       # sopla
			2: boca = maxf(boca, fuerza * 0.62 * (1.0 - busca)); son = maxf(son, fuerza * 0.22)                              # grito corto
	_ga = _grito(dt)
	_suena_grito()
	var ga := _ga
	if ga.x > 0.0:                    # arrancada y cambio de sentido: serio mientras se prepara, grito al salir disparado
		cen = maxf(cen, 0.85 * ga.x)
		cej = minf(cej, 0.1)
		var apr := ga.w * (1.0 - ga.y - ga.z)
		son = lerpf(son, 0.30 * ga.y + 0.55 * ga.z + 0.12 * apr, ga.x)
		boca = lerpf(boca, 0.95 * ga.y + 0.24 * ga.z + 0.05 * apr, ga.x)
		mor = 0.0
		aprieta = lerpf(aprieta, 0.55 * (1.0 - ga.w) * (1.0 - ga.y - ga.z), ga.x)
		ent = maxf(ent, lerpf(0.22, 0.34, ga.y) * ga.x)
	if _cae_t < 0.75:
		var toca := (1.0 - smoothstep(0.08, 0.24, _cae_t)) * _cae_f
		var suelta_aire := smoothstep(0.14, 0.26, _cae_t) * (1.0 - smoothstep(0.42, 0.75, _cae_t)) * _cae_f
		cen = maxf(cen, toca)
		aprieta = maxf(aprieta, toca)
		ent = maxf(ent, toca * 0.5)
		mor = maxf(mor, suelta_aire * 0.8)
		boca = maxf(boca, suelta_aire * 0.24)
	_entorna = lerpf(_entorna, ent, 1.0 - exp(-dt * 20.0))
	_golpe = move_toward(_golpe, 0.0, dt * 2.6)
	_resp = move_toward(_resp, 0.0, dt * 3.2)
	cen = maxf(cen, _golpe)
	# respiración: más honda y rápida cuanto más cansado; en reposo casi no se nota
	_fase += dt * TAU * lerpf(0.24, 0.85, cansancio)
	var aire := 0.5 + 0.5 * sin(_fase)
	boca = maxf(boca, cansancio * (0.10 + 0.30 * aire)) + 0.22 * _resp
	cej += 0.10 * aire * cansancio
	if vel < 0.6:      # quieto: gestos pequeños y sueltos
		_th -= dt
		if _th <= 0.0:
			_th = _az.randf_range(1.4, 4.5)
			var c := _az.randf()
			_humor = [0.0, 0.0, 0.0] if c < 0.40 else ([0.22, 0.10, 0.0] if c < 0.62 else ([0.0, 0.55, 0.0] if c < 0.80 else [-0.20, 0.0, 0.35]))
		son += _humor[0]
		cej += _humor[1]
		cen += _humor[2]
	var meta := [clampf(boca, 0.0, 1.0), clampf(son, -1.0, 1.0), clampf(cej, 0.0, 1.0), clampf(cen, 0.0, 1.0)]
	var k := 1.0 - exp(-dt * (18.0 if _golpe > 0.05 or _resp > 0.1 or _esf_t < 0.9 or _cae_t < 0.75 or gira else 7.0))
	for i in 4:
		gesto[i] = lerpf(gesto[i], meta[i], k)
	# labios y lengua: hablando mandan los sonidos; callado, acompañan a la respiración, al esfuerzo y a tragar de vez en cuando
	if habla.habla():
		var v := habla.paso(dt)
		var kh := 1.0 - exp(-dt * 46.0)
		_hs = lerpf(_hs, 0.06 + 0.07 * sin(tiempo * 0.9) + 0.05 * sin(tiempo * 2.3 + 1.0), 1.0 - exp(-dt * 3.0))      # se habla con media sonrisa que va y viene
		for i in 6:
			formas[i] = lerpf(formas[i], v[i] + BocaHabla.SONRIE[i] * _hs * (1.0 - 0.75 * v[6]), kh)
		gesto[0] = 0.0
		gesto[1] = _hs
		gesto[2] = lerpf(gesto[2], 0.10 + 0.55 * habla.acento * (0.5 + 0.5 * sin(tiempo * 1.7)), 1.0 - exp(-dt * 14.0))
		labios = labios.lerp(Vector4(0.0, -0.62, -v[7], v[6] * 0.55), kh)
		lengua = lengua.lerp(Vector2(v[8], v[9]), kh)
		return
	_traga -= dt
	if _traga < -0.7:
		_traga = _az.randf_range(7.0, 16.0)
	var tr := sin(clampf(-_traga / 0.7, 0.0, 1.0) * PI) * (1.0 - cansancio)
	var ap := clampf(cen * 0.55 * (1.0 - smoothstep(0.04, 0.2, boca)) + tr, 0.0, 1.0)
	labios = labios.lerp(Vector4(0.30 * _resp + 0.22 * cansancio * (1.0 - aire), 0.10 * boca + 0.25 * son, 0.35 * boca, ap), k)
	labios.x = maxf(labios.x, mor)
	labios.w = maxf(labios.w, aprieta * (1.0 - smoothstep(0.04, 0.2, boca)))
	lengua = lengua.lerp(Vector2(0.10 + 0.25 * tr, -0.15), k)

## Salida disparada: ceño y dientes apretados mientras carga; al despegar, «YYY…» con los dientes a la vista y «…HAAAA» a boca llena.
## (cuánto manda, HAAA, YYY, dientes apretados)
var _ga := Vector4.ZERO
var _gr := 9.0                            # s desde que dispara
## La voz del grito va en el archivo privado de cada personaje; sin ella, solo se ve. Es corto y va solo en el impulso: la boca se abre
## justo cuando el pie empuja, también a cámara lenta (el sonido no se ralentiza).
const GRITO := "grito.ogg"
const GRITO_HAA := 0.10                 # s del archivo en que se abre la boca
var _voz: AudioStreamPlayer
var _gritado := false
func _suena_grito() -> void:
	if _gr > 2.0:
		if _gritado and _voz and _voz.playing and _voz.get_playback_position() < GRITO_HAA: _voz.stop()      # se arrepintió antes de salir
		_gritado = false
		return
	if _gritado and _gr < -0.3: _gritado = false                # otra salida seguida
	if _gritado or _gr > 0.05 or -_gr / maxf(Engine.time_scale, 0.05) > GRITO_HAA: return
	_gritado = true
	if _voz == null:
		if not ResourceLoader.exists(dir + GRITO): return
		_voz = AudioStreamPlayer.new()
		_voz.stream = load(dir + GRITO)
		add_child(_voz)
	_voz.volume_db = -12.0
	_voz.pitch_scale = randf_range(0.99, 1.01)      # su tono: apenas varía
	_voz.play()
	voces += 1
var voces := 0

func _grito(dt: float) -> Vector4:
	if jugador == null or not is_instance_valid(jugador): return Vector4.ZERO
	var pi := jugador.pivote
	var ar := jugador.arrancada
	var c := 0.0                          # cuánto lleva cargando
	if pi and pi.activo and pi.derrape:
		_gr = pi.t - pi.ts
		c = pi.t
	elif ar and ar.activo:
		_gr = ar.t - Nitro.EMPUJA - ar.retraso()
		c = ar.t
	elif _gr < 0.0 or _gr > 1.0 or jugador.state != PlayerController.State.GROUND:
		_gr = 9.0
		return Vector4.ZERO
	else: _gr += dt
	var haa := smoothstep(-0.03, 0.05, _gr)
	var fin := 1.0 - smoothstep(0.38, 0.70, _gr)
	return Vector4(fin, haa, smoothstep(-0.12, -0.06, _gr) * (1.0 - haa), smoothstep(0.05, 0.16, c) if _gr < 0.0 else 1.0)

## Hacia dónde mira: al correr, al camino que viene; en el aire, a donde va a caer; colgado, arriba; quieto, curiosea
func _mirar(dt: float, mundo: Basis, ojo: Vector3) -> void:
	var d := mundo * Vector3.BACK
	_tf -= dt
	if sitio != null:
		d = (sitio as Vector3) - ojo
	elif jugador and is_instance_valid(jugador):
		var S := PlayerController.State
		var v := jugador.velocity
		var h := Vector3(v.x, 0, v.z)
		if jugador.state in [S.AIR, S.SKILL, S.VAULT] and h.length() + absf(v.y) > 1.0:
			d = h.normalized() * maxf(h.length(), 0.5) + Vector3(0, minf(v.y, 0.0) * 0.8 - 1.2, 0)
		elif jugador.state in [S.HANG, S.WALLCLIMB, S.CLIMB_UP]:
			d = mundo * Vector3(0, 0.45, 1)
		elif jugador.pivote and jugador.pivote.activo and jugador.pivote.derrape:
			d = jugador.pivote.d1 + Vector3(0, -0.04, 0)
		elif h.length() > 1.2:
			d = h.normalized() + Vector3(0, -0.13, 0)
		elif _tf > 0.0:
			d = mundo * _foco
	elif _tf > 0.0:
		d = mundo * _foco
	if musculos.mira is Vector3:
		d = mundo * (musculos.mira as Vector3).normalized()
		_tf = 0.3
	elif musculos.mira is String or plano > 0.02:
		var ca := get_viewport().get_camera_3d()
		if ca: d = (ca.global_position - ojo).normalized()
		_tf = 0.3
	if _tf <= 0.0:      # quieto: a veces a la cámara, a veces alrededor
		_tf = _az.randf_range(0.7, 3.0)
		var cam := get_viewport().get_camera_3d()
		var a := mundo.inverse() * ((cam.global_position - ojo).normalized() if cam else Vector3.BACK)
		if cam and a_camara and a.z > 0.75 and _az.randf() < 0.72:
			_foco = a
			_lejos = cam.global_position.distance_to(ojo)
		else:
			_foco = Vector3(_az.randf_range(-0.26, 0.26), _az.randf_range(-0.05, 0.07), 1.0)      # al frente y a la altura de los ojos, no al suelo
			_lejos = 4.0
	var l := mundo.inverse() * d.normalized()
	var m := Vector2.ZERO
	if l.z > 0.05:
		m = Vector2(l.x, l.y) / l.z * 0.0105
		m = Vector2(clampf(m.x, -0.0038, 0.0038), clampf(m.y, -0.0046, 0.0030))
	if sitio != null and (not captura.is_empty() or habla.habla()):
		_duda_t -= dt
		if _duda_t < -0.45:
			_duda_t = _az.randf_range(2.2, 4.2)
			_duda = _az.randf_range(0.0016, 0.0024) * (1.0 if _az.randf() < 0.5 else -1.0)
		if _duda_t < 0.0: m += Vector2(_duda, 0.0009)
	_tm -= dt
	if _tm <= 0.0:
		_tm = _az.randf_range(0.35, 1.5)
		_meta = Vector2(_az.randfn(0.0, 0.00035), _az.randfn(0.0, 0.0002)).limit_length(0.0008)
	if fijo >= 0.0 and sitio == null:
		m = Vector2.ZERO
		_meta = Vector2.ZERO
	var cerca := (sitio as Vector3).distance_to(ojo) if sitio != null else (_lejos if _tf > 0.0 else 4.0)
	_cruce = lerpf(_cruce, minf(0.0286 / maxf(cerca, 0.25) * 0.0105, 0.0010), 1.0 - exp(-dt * 14.0))
	# los ojos van a saltos: rápidos si el cambio es grande, y luego se quedan quietos
	var dif := (m + _meta) - _mira
	_mira += dif * (1.0 - exp(-dt * (42.0 if dif.length() > 0.0007 else 14.0)))
