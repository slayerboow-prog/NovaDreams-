class_name Tajos
extends RefCounted
## LAS FICHAS DE LA ESPADA. Cada corte es un dato: de qué toma sale, desde qué segundo, en qué tramos corta la hoja, cuándo se puede
## encadenar el siguiente, a qué distancia se planta, cuánto quita y qué le hace al enemigo. Medido con tests/combate_libre/mide.gd.
## Los tres primeros salen de UNA sola toma: si sigues pulsando no hay costura entre ellos.
const F := {
	"uno": {"clip": "sword_regular_combo", "de": 0.06, "cortes": [[0.15, 0.27]], "libre": 0.36, "alcance": 1.15, "ritmo": 1.25, "dano": 8.0, "fuerza": 0.45, "empuje": 0.42, "encaja": "hit_head", "efecto": "encaja"},
	"dos": {"clip": "sword_regular_combo", "de": 0.47, "cortes": [[0.64, 0.83]], "libre": 0.90, "alcance": 1.15, "ritmo": 1.30, "dano": 8.0, "fuerza": 0.50, "empuje": 0.42, "encaja": "hit_chest", "efecto": "encaja"},
	"tres": {"clip": "sword_regular_combo", "de": 0.96, "cortes": [[1.06, 1.27]], "libre": 1.33, "alcance": 1.20, "ritmo": 1.25, "dano": 10.0, "fuerza": 0.62, "empuje": 0.60, "encaja": "hit_head", "efecto": "encaja"},
	"remate": {"clip": "sword_regular_c_rm", "de": 0.02, "cortes": [[0.07, 0.26], [0.57, 0.73]], "libre": 1.06, "alcance": 1.25, "ritmo": 1.15, "dano": 11.0, "fuerza": 1.0, "empuje": 0.5, "encaja": "hit_chest", "efecto": "remate"},
	"entrada": {"clip": "sword_attack_rm", "de": 0.10, "cortes": [[0.45, 0.63]], "libre": 0.74, "alcance": 1.35, "ritmo": 1.20, "dano": 11.0, "fuerza": 0.70, "empuje": 0.5, "encaja": "hit_chest", "efecto": "encaja"},
	# variantes: pausa y pulsa = lo lanzas al aire y subes con él · palanca hacia atrás = corte en redondo a todos los que te rodean
	"alza": {"clip": "sword_regular_a", "de": 0.06, "cortes": [[0.17, 0.33]], "libre": 0.40, "alcance": 1.10, "ritmo": 1.05, "dano": 10.0, "fuerza": 0.75, "empuje": 0.0, "encaja": "hit_chest", "efecto": "eleva", "sube": 0.20},
	"giro": {"clip": "sword_regular_b", "de": 0.10, "cortes": [[0.17, 0.46]], "libre": 0.50, "alcance": 1.10, "ritmo": 0.95, "dano": 13.0, "fuerza": 0.80, "empuje": 0.9, "encaja": "hit_chest", "efecto": "encaja", "vuelta": -360.0},
	# contraataques: tras la finta, a la espalda · tras la parada, hacia arriba
	"contra_finta": {"clip": "sword_regular_b", "de": 0.10, "cortes": [[0.17, 0.46]], "libre": 0.52, "alcance": 1.05, "ritmo": 0.95, "dano": 24.0, "fuerza": 1.0, "empuje": 0.9, "encaja": "hit_chest", "efecto": "remate", "vuelta": -360.0},
	"contra_parada": {"clip": "sword_regular_a", "de": 0.06, "cortes": [[0.17, 0.33]], "libre": 0.40, "alcance": 1.05, "ritmo": 1.05, "dano": 18.0, "fuerza": 1.0, "empuje": 0.0, "encaja": "hit_head", "efecto": "eleva", "sube": 0.20},
	"dash": {"clip": "sword_attack_rm", "de": 0.34, "cortes": [[0.44, 0.63]], "libre": 0.74, "alcance": 1.30, "ritmo": 1.25, "dano": 14.0, "fuerza": 0.80, "empuje": 0.85, "encaja": "hit_chest", "efecto": "encaja"},      # al final del dash recto
	"aire1": {"clip": "sword_regular_combo", "de": 0.08, "cortes": [[0.14, 0.27]], "libre": 0.36, "alcance": 1.10, "ritmo": 1.15, "dano": 7.0, "fuerza": 0.40, "empuje": 0.0, "encaja": "hit_chest", "efecto": "eleva"},
	"aire2": {"clip": "sword_regular_b", "de": 0.10, "cortes": [[0.17, 0.44]], "libre": 0.47, "alcance": 1.05, "ritmo": 0.95, "dano": 9.0, "fuerza": 0.50, "empuje": 0.0, "encaja": "hit_head", "efecto": "eleva", "vuelta": -360.0},
	"picado": {"clip": "sword_attack_air_vertical", "de": 0.08, "cortes": [[0.19, 0.44], [0.84, 1.00]], "libre": 1.20, "alcance": 1.05, "ritmo": 1.25, "dano": 13.0, "fuerza": 1.0, "empuje": 0.0, "encaja": "hit_chest", "efecto": "clava", "cae": [0.68, 0.94]},
}
const SUELO := ["uno", "dos", "tres", "remate"]
const AIRE := ["aire1", "aire2", "picado"]
