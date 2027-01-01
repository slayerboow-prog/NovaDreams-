class_name MiradorRun
extends SaltoRun
## ORIGINS · la llegada a las Ruinas: la cornisa desde la que se ve la isla entera. Se cruza y, por la puerta, se entra.

const REG_M := "origins_mirador"

func _init() -> void:
	id = "mirador"
	phase = "mirador"

func _reg() -> String:
	return REG_M

func _nombre() -> String:
	return "EL MIRADOR"

func _texto() -> String:
	return ""

func _mundos() -> Array[String]:
	var out: Array[String] = ["mirador"]
	return out

func _crea(_k: String) -> Dimension:
	return DimMirador.new()

func _capitulo() -> Array:
	return []

func _abre_mision(_con_rotulo: bool) -> void:
	pass

func _premio() -> Vector2i:
	return Vector2i(50, 80)

func _despedida() -> Array:
	return ["", ""]

func _vuelve_a_la_ciudad() -> bool:
	return false

static func entrar(g: Node) -> SaltoRun:
	return SaltoRun.empieza(g, MiradorRun.new())

var _sale := 0.0
func tick(dt: float) -> void:
	super.tick(dt)
	if _hecho and is_instance_valid(root):
		_sale += dt
		if _sale > 0.4:
			_sale = -1e9
			_fade(func() -> void: RuinasRun.entrar.call_deferred(game))
