class_name AtletaCanto
extends RefCounted
## LOS PIES NO CRUZAN LO QUE SE SALTA. Última capa del cuerpo: mientras se pasa un obstáculo, talón, tobillo y puntera siguen
## una rampa que sube hasta la tapa antes de llegar y baja al otro lado; si la postura los deja por debajo, la pierna se dobla
## lo que falte. Solo depende de dónde está cada pie, así que no da saltos entre fotogramas.
const AIRE := 0.05          # m por encima de la tapa
const RAMPA := 2.6          # m que sube por metro que falta para el canto
const BORDE := 0.10         # m antes y después del obstáculo en los que ya va a la altura entera
const DOBLA_MAX := 0.42     # lo más encogida que queda la pierna, en partes de su largo

var sk: Skeleton3D
var h := {}

func _init(s: Skeleton3D) -> void:
	sk = s
	for sd: String in ["l", "r"]:
		h[sd] = [sk.find_bone("thigh_" + sd), sk.find_bone("calf_" + sd), sk.find_bone("foot_" + sd), sk.find_bone("ball_" + sd)]

## o: {p0, dir, top, front, depth} del obstáculo, en el mundo
func aplica(o: Dictionary) -> void:
	var gt := sk.global_transform
	var inv := gt.affine_inverse()
	var p0: Vector3 = o.p0
	var dir: Vector3 = o.dir
	for sd: String in h:
		var b: Array = h[sd]
		var a: Vector3 = gt * sk.get_bone_global_pose(b[2]).origin
		var m: Vector3 = gt * sk.get_bone_global_pose(b[3]).origin
		var v := (m - a).normalized()
		var falta := 0.0
		for q: Vector3 in [a, m, m + v * 0.07, a - v * 0.05 + Vector3(0, -0.05, 0)]:
			var x := (q - p0).dot(dir)
			var fuera := maxf(maxf(float(o.front) - x, x - float(o.front) - float(o.depth)) - BORDE, 0.0)
			falta = maxf(falta, float(o.top) + float(o.get("aire", AIRE)) - fuera * RAMPA - q.y)
		if falta > 0.002: _sube(b, a + Vector3.UP * falta, dir, gt, inv)

func _sube(b: Array, meta: Vector3, dir: Vector3, gt: Transform3D, inv: Transform3D) -> void:
	var c := gt * sk.get_bone_global_pose(b[0]).origin
	var k := gt * sk.get_bone_global_pose(b[1]).origin
	var pie := sk.get_bone_global_pose(b[2])
	var a := gt * pie.origin
	var l1 := c.distance_to(k)
	var l2 := k.distance_to(a)
	var t := meta - c
	var corta := (l1 + l2) * DOBLA_MAX
	if t.length() < corta:      # demasiado cerca de la cadera: el pie se aparta hacia delante o atrás, no se mete en el cuerpo
		var hz := Vector3(t.x, 0, t.z)
		var lado := hz.normalized() if hz.length() > 0.05 else dir
		t = lado * sqrt(maxf(corta * corta - t.y * t.y, hz.length_squared())) + Vector3.UP * t.y
	var d := clampf(t.length(), 0.05, l1 + l2 - 0.005)
	var u := t.normalized()
	var rod := (k - c) - u * (k - c).dot(u)      # la rodilla sigue doblando hacia donde doblaba
	if rod.length() < 0.03: rod = dir - u * dir.dot(u)
	rod = rod.normalized()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var k2 := c + u * l1 * ca + rod * l1 * sqrt(1.0 - ca * ca)
	_gira(b[0], inv.basis * (k - c), inv.basis * (k2 - c))
	var ak := gt * sk.get_bone_global_pose(b[2]).origin
	var kk := gt * sk.get_bone_global_pose(b[1]).origin
	_gira(b[1], inv.basis * (ak - kk), inv.basis * (c + u * d - kk))
	sk.set_bone_global_pose(b[2], Transform3D(pie.basis, sk.get_bone_global_pose(b[2]).origin))

func _gira(i: int, de: Vector3, a: Vector3) -> void:
	if de.length() < 0.001 or a.length() < 0.001: return
	var g := sk.get_bone_global_pose(i)
	sk.set_bone_global_pose(i, Transform3D(Basis(Quaternion(de.normalized(), a.normalized())) * g.basis, g.origin))
