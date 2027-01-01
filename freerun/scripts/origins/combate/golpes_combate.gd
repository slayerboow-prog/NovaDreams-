class_name GolpesCombate
extends RefCounted
## LAS FICHAS DE LOS GOLPES. Cada ataque es un dato, no un trozo de programa: qué toma lo anima, en qué segundo llega
## el golpe (antes es preparación; después, recuperación), cuándo vuelve el mando, a qué distancia del rival hay que
## estar para que el puño o el pie lo alcance, con qué miembro pega, cuánto quita, cuánto lo empuja y cómo lo encaja.
## Añadir un golpe es añadir una ficha y su toma. Los tiempos y alcances están medidos con tests/duelo_mision/mide.gd.
##   en       s de la toma en que el miembro llega más lejos: ahí se comprueba si toca
##   libre    s en que se puede volver a mandar (la recuperación obliga: no se corta antes)
##   alcance  metros entre los dos cuerpos para que llegue justo
##   giro     grados a su derecha a los que la toma pega de verdad (casi ninguna captura golpea recta): el cuerpo se
##            encara girado eso mismo, y el golpe va al rival
##   sigue    toma con la que se incorpora después (el barrido acaba agachado)
const FICHAS := {
	# --- puños
	"jab": {"nombre": "JAB", "clip": "punch_jab", "en": 0.30, "libre": 0.62, "alcance": 0.92, "giro": -9.9, "miembro": "hand_l", "dano": 6, "empuje": 0.10, "encaja": "hit_head", "fuerza": 0.35},
	"jab_der": {"nombre": "JAB DE DERECHA", "clip": "fighting_right_jab", "en": 0.40, "libre": 0.66, "alcance": 1.03, "giro": 39.0, "miembro": "hand_r", "dano": 6, "empuje": 0.10, "encaja": "hit_chest", "fuerza": 0.35},
	"jab_izq": {"nombre": "JAB DE IZQUIERDA", "clip": "fighting_left_jab", "en": 0.45, "libre": 0.70, "alcance": 0.95, "giro": 25.2, "miembro": "hand_l", "dano": 6, "empuje": 0.10, "encaja": "hit_chest", "fuerza": 0.35},
	"directo": {"nombre": "DIRECTO", "clip": "punch_cross", "en": 0.57, "libre": 0.95, "alcance": 0.96, "giro": -13.3, "miembro": "hand_r", "dano": 11, "empuje": 0.30, "encaja": "hit_head", "fuerza": 0.60},
	"barrido": {"nombre": "BARRIDO BAJO", "clip": "melee_hook", "sigue": "melee_hook_rec", "en": 0.32, "libre": 0.98, "alcance": 1.42, "giro": -7.6, "miembro": "hand_r", "dano": 9, "empuje": 0.20, "encaja": "hit_chest", "fuerza": 0.50},
	"martillo": {"nombre": "MARTILLO", "clip": "jump_attack", "en": 1.30, "libre": 1.85, "alcance": 0.99, "giro": 18.2, "miembro": "hand_r", "dano": 20, "empuje": 0.45, "encaja": "idle_shield_break", "fuerza": 1.0},
	# --- patadas
	"frontal": {"nombre": "PATADA FRONTAL", "clip": "kick_front", "en": 0.43, "libre": 0.95, "alcance": 1.10, "giro": 39.1, "miembro": "foot_l", "dano": 10, "empuje": 0.45, "encaja": "hit_chest", "fuerza": 0.55},
	"empuje": {"nombre": "PATADA DE EMPUJE", "clip": "kick_breach", "en": 0.83, "libre": 1.35, "alcance": 0.99, "giro": 11.2, "miembro": "foot_r", "dano": 16, "empuje": 1.10, "encaja": "hit_chest", "fuerza": 0.90},
	"circular": {"nombre": "PATADA CIRCULAR", "clip": "kick_roundhouse", "en": 0.38, "libre": 0.90, "alcance": 1.24, "giro": 40.3, "miembro": "foot_l", "dano": 12, "empuje": 0.35, "encaja": "hit_head", "fuerza": 0.65},
	"lateral": {"nombre": "PATADA LATERAL", "clip": "kick_side", "en": 0.43, "libre": 0.95, "alcance": 1.00, "giro": 42.3, "miembro": "foot_r", "dano": 12, "empuje": 0.60, "encaja": "hit_chest", "fuerza": 0.65},
	"giratoria": {"nombre": "PATADA GIRATORIA", "clip": "kick_spin", "en": 0.57, "libre": 1.30, "alcance": 1.22, "giro": 74.0, "miembro": "foot_l", "dano": 18, "empuje": 0.90, "encaja": "hit_head", "fuerza": 0.95},
}
## Los ataques que solo hace el rival (medidos igual). `lejos`: arranca desde lejos (se coloca con el corte de cámara);
## `suelta`: el segundo en que suelta lo que tira (entonces «en» es cuando llega)
const DEL_RIVAL := {
	"zarpazo": {"nombre": "ZARPAZO", "clip": "zombie_scratch", "en": 0.62, "alcance": 1.08, "giro": 2.6, "fuerza": 0.6},
	"mazazo": {"nombre": "MAZAZO", "clip": "two_handed_overhead_slam", "en": 0.77, "alcance": 0.99, "giro": -19.0, "fuerza": 0.95},
	"embestida": {"nombre": "EMBESTIDA", "clip": "shield_dash_rm", "en": 0.22, "alcance": 1.38, "giro": -46.8, "fuerza": 0.8},
	"reves": {"nombre": "REVÉS", "clip": "one_hand_slash_combo", "en": 0.50, "alcance": 0.88, "giro": 4.9, "fuerza": 0.5},
	"carga": {"nombre": "CARGA", "clip": "sword_dash_rm", "en": 0.83, "alcance": 4.55, "giro": -15.2, "fuerza": 1.0, "lejos": true},
	"lanza": {"nombre": "LANZAMIENTO", "clip": "throw_ball", "en": 0.95, "suelta": 0.63, "alcance": 3.3, "giro": -20.1, "fuerza": 0.7, "lejos": true},
}

## Qué golpe sale con cada botón según hacia dónde se empuja la palanca respecto al rival
const MAPA := {
	"puno": {"neutro": ["jab", "jab_der", "jab_izq"], "delante": ["directo"], "izq": ["barrido"], "der": ["barrido"], "atras": ["martillo"]},
	"patada": {"neutro": ["frontal"], "delante": ["empuje"], "izq": ["circular"], "der": ["lateral"], "atras": ["giratoria"]},
}

## `hacia`: neutro, delante, izq, der o atras. `n`: cuántos golpes de ese botón se llevan seguidos (los jabs alternan de mano)
static func elige(boton: String, hacia: String, n: int) -> String:
	var l: Array = (MAPA.get(boton, {}) as Dictionary).get(hacia, [])
	return String(l[n % l.size()]) if not l.is_empty() else ""

## Hacia dónde se empuja la palanca respecto al rival (`mueve` y `al_rival`, en el suelo del mundo)
static func hacia_donde(mueve: Vector3, al_rival: Vector3) -> String:
	if mueve.length() < 0.35 or al_rival.length() < 0.01:
		return "neutro"
	var m := Vector2(mueve.x, mueve.z).normalized()
	var r := Vector2(al_rival.x, al_rival.z).normalized()
	var c := m.dot(r)
	if c > 0.64: return "delante"
	if c < -0.64: return "atras"
	return "der" if r.cross(m) > 0.0 else "izq"
