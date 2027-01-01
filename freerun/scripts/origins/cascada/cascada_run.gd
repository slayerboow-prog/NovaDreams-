class_name CascadaRun
extends SaltoRun
## ORIGINS · lo que hay detrás de la cascada de las Ruinas. No sale en ningún menú: se entra por el agua (CascadaFuera).
## Usa la base de las misiones de la historia, con un solo mundo (DimCascada) y Sebastián por radio.

const REG_C := "origins_cascada"

func _init() -> void:
	id = "cascada"
	phase = "cascada"

func _reg() -> String:
	return REG_C

func _nombre() -> String:
	return "EL ÚLTIMO SANTUARIO"

func _texto() -> String:
	return CascadaGuion.TEXTO

func _mundos() -> Array[String]:
	var out: Array[String] = ["cascada"]
	return out

func _crea(_k: String) -> Dimension:
	return DimCascada.new()

func _capitulo() -> Array:
	return []

func _abre_mision(_con_rotulo: bool) -> void:
	pass                                          # nadie anuncia nada: se entra en silencio

func _premio() -> Vector2i:
	return Vector2i(400, 600)

func _despedida() -> Array:
	return ["", ""]

func _vuelve_a_la_ciudad() -> bool:
	return false

static func entrar(g: Node) -> SaltoRun:
	return SaltoRun.empieza(g, CascadaRun.new())

## ¿Ya ha despertado la luz? (para siempre)
static func despierta() -> bool:
	return bool(SaltoRun.hecho_de(REG_C).get("luz", false))

static func guarda_luz() -> void:
	var s := SaltoRun.hecho_de(REG_C).duplicate(true)
	s.luz = true
	SaveData.records[REG_C] = s
	SaveData.save()

func _levanta() -> void:
	super._levanta()
	if is_instance_valid(sebas):                # aquí no llega nadie más: habla por radio
		sebas.queue_free()
	sebas = null

var _sale := 0.0
func tick(dt: float) -> void:
	super.tick(dt)
	if _hecho and is_instance_valid(root):
		_sale += dt
		if _sale > 7.0 and not charla.hablando():
			_sale = -1e9
			_fade(func() -> void: fuera.call_deferred(game))

## De vuelta a las Ruinas, delante de la cascada
static func fuera(g: Node) -> void:
	var r := RuinasRun.entrar(g)
	r.cp = [CascadaFuera.AGUA + Vector3(0.0, 0.15, 11.5), Vector3(0, 0, 1)]
	r._go(r.cp)
	r._objetivo()
