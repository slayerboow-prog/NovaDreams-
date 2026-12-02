class_name CompJudge
extends RefCounted
## Juez de los modos competitivos. Puntúa igual al jugador y al rival, a partir del resultado
## real de cada recepción (PlayerController.landed) y de la posición donde cae.

const EXEC := {"perfect": 1.0, "clean": 0.85}

static func rotations(trick: Dictionary) -> float:
	if trick.is_empty():
		return 0.0
	return float(trick.get("flips", 0)) + float(trick.get("rolls", 0)) + float(trick.get("spins", 0)) \
		+ float(trick.get("twist_halves", 0)) * 0.5

## FLIP CHALLENGE: nota de un intento.
##   dificultad del truco · rotaciones · ejecución (calidad de la recepción, según la superficie) ·
##   control del cuerpo (lo recto que cae) · precisión (distancia a la diana) · errores y caídas.
static func flip_score(result: Dictionary, surface: Dictionary, land_pos: Vector3, target: Vector3) -> Dictionary:
	var trick: Dictionary = result.get("trick", {})
	var q := String(result.get("quality", "crash"))
	var dif := float(trick.get("difficulty", 0.0)) if not trick.is_empty() else 0.0
	var rot := rotations(trick)
	var exec := float(EXEC.get(q, 0.0))
	if q == "sloppy":
		exec = float(surface.sloppy)
	var err := float(result.get("error", 90.0))
	var control := clampf(1.0 - err / 45.0, 0.0, 1.0)
	var dist := Vector2(land_pos.x - target.x, land_pos.z - target.z).length()
	var prec := clampf(1.0 - dist / float(surface.prec_r), 0.0, 1.0) if q != "crash" else 0.0
	var base := 2.0 + dif * 2.0 + rot * 0.8 if not trick.is_empty() else 0.5
	var score := base * exec * (0.75 + 0.25 * control) + prec * 1.5
	var pen := 0.0
	if q == "crash":
		pen += float(surface.crash)
	elif bool(result.get("hard", false)) and not bool(result.get("rolled", false)):
		pen += float(surface.hard_pen)
	score = snappedf(score - pen, 0.1)
	var name := String(trick.get("name", "Salto")) if not trick.is_empty() else "Salto sin giro"
	return {"score": score, "name": name, "quality": q, "dif": dif, "rot": rot, "exec": exec,
		"control": control, "prec": prec, "dist": dist, "pen": pen}

## Valor de un intento que no llega a hacerse (se acaba el tiempo de la ronda)
const NO_ATTEMPT := 0.0

# ------------------------------------------------------------------ Freestyle Battle

## Juez de la batalla de 60 s: recompensa dificultad, combos, variedad y recepciones limpias;
## penaliza caídas y repetir el mismo truco (cada repetición vale menos: 100 %, 70 %, 45 %,
## 25 %, 10 % y después 5 %).
class Freestyle:
	extends RefCounted
	const REPEAT := [1.0, 0.7, 0.45, 0.25, 0.1]
	const CRASH_PEN := 150
	const NEW_BONUS := 50
	const CHAIN_WIN := 2.2                  # s entre recepciones para seguir el combo
	var score := 0
	var counts := {}
	var chain := 0
	var last_land_t := -99.0
	var tricks_landed := 0
	var falls := 0
	var best := {}                          # mejor truco {name, points}
	var feed: Array = []                    # últimos [nombre, puntos]

	static func key_of(name: String) -> String:
		return name.replace(" +¼", "").replace(" Hyper", "").replace(" Combinado", "")

	## Devuelve los puntos de esta recepción (negativos si es caída)
	func on_land(result: Dictionary, t: float) -> int:
		var trick: Dictionary = result.get("trick", {})
		var q := String(result.get("quality", ""))
		if q == "crash":
			return on_fall(t)
		if trick.is_empty():
			return 0
		var name := String(trick.get("name", ""))
		var k := key_of(name)
		var n := int(counts.get(k, 0))
		var rep: float = REPEAT[n] if n < REPEAT.size() else 0.05
		var exec := float(EXEC.get(q, 0.5))
		if t - last_land_t <= CHAIN_WIN:
			chain += 1
		else:
			chain = 0
		last_land_t = t
		var mult := 1.0 + 0.15 * mini(chain, 6)
		var dif := float(trick.get("difficulty", 1.0))
		var pts := int(round(100.0 * (1.0 + dif * 1.5 + CompJudge.rotations(trick) * 0.4) * exec * rep * mult))
		if n == 0:
			pts += NEW_BONUS
		counts[k] = n + 1
		score += pts
		tricks_landed += 1
		if pts > int(best.get("points", 0)):
			best = {"name": name, "points": pts}
		feed.push_front([name, pts])
		if feed.size() > 4:
			feed.pop_back()
		return pts

	func on_fall(t: float) -> int:
		chain = 0
		last_land_t = t
		falls += 1
		score -= CRASH_PEN
		feed.push_front(["Caída", -CRASH_PEN])
		if feed.size() > 4:
			feed.pop_back()
		return -CRASH_PEN

	var variety_override := -1              # rival online: lo que dice su juego

	func variety() -> int:
		return counts.size() if variety_override < 0 else variety_override
