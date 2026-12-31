class_name GoticRun
extends SaltoRun
## «La caída de la tarde», en el barrio abierto. Por ahora, la base: se entra en El Gòtic con Sebas y se puede recorrer.

const REG_G := "origins_gotic"

func _reg() -> String:
	return REG_G

func _nombre() -> String:
	return "LA CAÍDA DE LA TARDE"

func _texto() -> String:
	return MeteoritoGuion.TEXTO

func _base() -> Vector3:
	return Vector3.ZERO

func _mundos() -> Array[String]:
	var out: Array[String] = ["gotic"]
	return out

func _crea(_k: String) -> Dimension:
	return DimGotic.new()

func _capitulo() -> Array:
	return ["CAPÍTULO 1", "LA CAÍDA DE LA TARDE", ""]

func _con_prologo() -> bool:
	return true

func _primera() -> String:
	return "k_01"

func _despedida() -> Array:
	return ["BARCELONA", "Ciudad libre. El siguiente capítulo espera bajo la luz dorada"]

## Ya está en la ciudad: al acabar no hay que traerla
func _vuelve_a_la_ciudad() -> bool:
	return false

func _premio() -> Vector2i:
	return Vector2i(300, 500)

static func entrar(g: Node) -> SaltoRun:
	return SaltoRun.empieza(g, GoticRun.new())
