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

## Es una entrada, no una misión: al cruzar la puerta no hay rótulo ni premio, se está dentro
func _acaba() -> void:
	_hecho = true
	SaveData.records[REG_M] = {"done": true}
	SaveData.save()

static func entrar(g: Node) -> SaltoRun:
	return SaltoRun.empieza(g, MiradorRun.new())

var _pasa := false
func tick(dt: float) -> void:
	super.tick(dt)
	if _hecho and not _pasa and is_instance_valid(root):
		_pasa = true
		_cruza_puerta()

## El cartel tapa los segundos que tardan en levantarse las Ruinas
func _cruza_puerta() -> void:
	var g := game
	var ok: bool = await RuinasPaquete.traer(g.ui)
	if active != self: return                          # se ha ido a otro sitio mientras tanto
	if ok:
		RuinasRun.entrar(g)
		return
	g.ui.popup("No se han podido descargar las Ruinas. Revisa la conexión y vuelve a intentarlo.", HudEstilo.ORO)
	_hecho = false
	_pasa = false
	_fin_t = -1.0
	_go(_control(act.controles.size() - 1))
