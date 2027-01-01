class_name RecetasBcn
extends RefCounted
## RECETAS DEL TRÁILER (mapa nuevo de Barcelona: centro, eix, mj, sagrada_f, arc, forum): demostraciones de parkour y trucos grandes
## hechas solo con los botones del juego. Cada receta es un diccionario:
##   {"barrio", "pos", "dir", "frames", "mando", "espera", "auto", "asiste", "ajustes", "f_ini", "f_fin", "hitos", ["visto"], ["cae"]}
##   "auto" = Settings.parkour_auto · "asiste" = Settings.rotation_assist · "ajustes" = otros Settings que hay que poner (y devolver después)
##   "f_ini" / "f_fin": primer fotograma en que ya va lanzado y último antes de pararse (para cortar el plano con el atleta en movimiento)
##   "hitos": [[fotograma, "nombre"], …] medidos en el verificador: movimientos (`move_performed`), "despega" y "cae:calidad"
##   "cae": true = la receta incluye una caída a propósito (bailed)
## Uso (lo mismo que hace el verificador recetas_prueba.gd):
##   var run := BcnRun.entrar(game, RecetasBcn.barrio_de(nombre))
##   var r := RecetasBcn.receta(nombre, run, pl)        # UNA POR TOMA: el mando guarda su estado dentro
##   Settings.parkour_auto = r.auto; Settings.rotation_assist = r.asiste; for k in r.ajustes: Settings.set(k, r.ajustes[k])
##   run.distrito.reparte(r.pos, true)
##   pl.set_spawn(Transform3D(Basis(), r.pos), r.dir); pl.respawn(); pl.camera_yaw = atan2(-r.dir.x, -r.dir.z)
##   (20 fotogramas quieto)  ·  game.router.scripted = func(i, _n): r.mando.call(i, f, pl); f += 1   durante r.frames
##   Antes de cada toma: game.combo.reset_all(); game.flow.reset()  (en flow el atleta corre un 6 % más y los fotogramas bailan)
## El mando limpia él mismo los botones mantenidos y fija `pl.camera_yaw` (el joystick va respecto a la cámara del juego),
## así que da igual dónde esté la cámara de cine. Los fotogramas se cuentan desde la primera llamada al mando.
## `espera`: nombres que `move_performed` tiene que emitir («A|B» = cualquiera de los dos). Los que empiezan por «~» no son
## movimientos con nombre del juego sino hechos medidos por el propio mando (velocidad, pivote...) y quedan en r.visto.
##
## VERIFICADO en el mapa nuevo con recetas_prueba.gd (3 tomas de cada una, con combo y flow reiniciados antes de cada toma): todas las de
## nombres() dan 3/3. Los fotogramas de cada una están en MEDIDO (toma 1; la primera toma de un proceso puede bailar 1 fotograma).
## NO SALE / NO HAY en el mapa nuevo: parques de parkour (man.parques vacío salvo en forum), barras de calle agarrables con carrera libre
## (las de man.red están a 2,2 m sobre un escalón de 0,5 m y con el paso tapado: solo las cadenas entre azoteas), Quadruple Gainer con
## menos de ~17 m de caída, quíntuple (cae mal) y Piru 1080 (cae mal) desde 17 m. Las azoteas tienen pretil casi siempre: se sale pasándolo.
const S := PlayerController.State

## nombre → [barrio, …]. Los trucos grandes («truco_*») salen todos del mismo borde de azotea: ver TRUCOS.
const SITIO := {
	"cadena": ["centro"], "viga": ["centro"], "tobogan": ["forum"],
	# muros de verdad: carrera por la pared, salto de pared, mortal desde la pared
	"wallrun_batllo": ["eix"], "wallgainer_batllo": ["eix"], "walljump_gracia": ["eix"],
	"wallrun_catedral": ["centro"], "walljump_catedral": ["centro"], "wallgainer_catedral": ["centro"],
	# mobiliario de verdad
	"vault_banco_gracia": ["eix"], "kong_banco_gracia": ["eix"], "precision_mesa": ["eix"],
	"vault_banco_catedral": ["centro"], "kong_banco_catedral": ["centro"], "kongup_coche": ["centro"], "vault_mesa": ["centro"],
	"kong_moto_espanya": ["mj"], "reverso_moto_espanya": ["mj"],
	# fachadas (man.subidas)
	"trepa_batllo": ["eix"], "trepa_catedral": ["centro"], "trepa_venecianes": ["mj"],
	# rectas
	"esprint_freno": ["eix"], "pivote": ["eix"], "recorte": ["eix"], "salto_largo": ["eix"], "caida_kipup": ["eix"],
	"esprint_freno_espanya": ["mj"], "pivote_espanya": ["mj"],
	# trucos saliendo de la carrera por la pared
	"wall_doble_cork_catedral": ["centro"], "wall_doble_gainer_catedral": ["centro"], "wall_full_catedral": ["centro"], "wall_doble_front_catedral": ["centro"],
	"wall_doble_cork_batllo": ["eix"],
	# caída de héroe desde una torre, sola o con truco en la caída libre
	"heroe_catedral": ["centro"], "heroe_triple_full": ["centro"], "heroe_triple_cork": ["centro"], "heroe_cuadruple": ["centro"], "heroe_palau": ["mj"],
	# coreografías
	"coreo_azotea_plaza": ["centro"], "coreo_muro_catedral": ["centro"], "coreo_torre": ["centro"], "coreo_batllo": ["eix"], "coreo_barras": ["centro"],
}
## TRUCOS GRANDES. Esprint por la azotea, SALTO junto al pretil (el juego lo pasa con un Reverse Vault y sale al vacío) y, ya en el aire,
## un gesto cada 7 fotogramas con AGRUPAR mantenido: ↓ atrás · ↑ adelante · → lateral / tirabuzón · ↘ cork · ↗ adelante con tirabuzón · ↖ aerial.
## Repetir el gesto del mortal = otra vuelta; cada → tras un mortal = medio tirabuzón más. Ajustes: trick_controls = 1, parkour_auto = false.
const B := Vector2(0, -1)
const F := Vector2(0, 1)
const L := Vector2(1, 0)
const CK := Vector2(0.7, -0.7)
const FT := Vector2(0.7, 0.7)
const AE := Vector2(-0.7, 0.7)
const TRUCOS := {
	"truco_doble_gainer": [[B, B], "Double Gainer"], "truco_triple_gainer": [[B, B, B], "Triple Gainer"], "truco_cuadruple_gainer": [[B, B, B, B], "Quadruple Gainer"],
	"truco_doble_front": [[F, F], "Double Front"], "truco_triple_front": [[F, F, F], "Triple Front"], "truco_cuadruple_front": [[F, F, F, F], "Quadruple Front"],
	"truco_triple_sideflip": [[L, L, L], "Triple Sideflip"],
	"truco_piru_720": [[B, L, L, L, L], "Piru 720"], "truco_full_in": [[B, B, L, L], "Full In"], "truco_double_full": [[B, B, L, L, L, L], "Double Full"],
	"truco_triple_full_in": [[B, B, B, L, L], "Triple Full In"], "truco_triple_full": [[B, B, B, L, L, L, L], "Triple Full"],
	"truco_cork_1080": [[CK, L, L], "Cork 1080"], "truco_cork_1440": [[CK, L, L, L, L], "Cork 1440"],
	"truco_doble_cork": [[CK, CK], "Double Cork"], "truco_triple_cork": [[CK, CK, CK], "Triple Cork"],
	"truco_front_double_full": [[F, L, L, L, L], "Front Double Full"], "truco_triple_arabian": [[F, F, F, L, L], "Triple Arabian"],
	"truco_doble_aerial": [[AE, AE], "Double Aerial"],
}
## dónde se hacen los trucos: sitio → [barrio, pos, dir, metros de carrera hasta el pretil]. «truco_triple_cork» a secas = sitio "centro";
## en otro sitio, «truco_triple_cork@sagrada» (vale cualquier truco de TRUCOS con cualquier sitio) o `truco_en(sitio, gestos, espera)`.
const BORDES := {
	"centro": ["centro", Vector3(396.09, 16.47, 51.79), Vector3(-0.383, 0, -0.924), 9.0],
	"sagrada": ["sagrada_f", Vector3(69.66, 10.76, 37.19), Vector3(0.707, 0, 0.707), 9.0],
	"sagrada2": ["sagrada_f", Vector3(-26.0, 17.92, 29.19), Vector3(0.707, 0, 0.707), 9.0],
	"arc": ["arc", Vector3(-13.8, 20.33, -128.65), Vector3(0.707, 0, 0.707), 8.0],
	"eix": ["eix", Vector3(-8.95, 29.75, -343.9), Vector3(0, 0, 1), 9.0],
	# de azotea a azotea, por encima de la calle (cae en otra azotea más baja)
	"azoteas_centro": ["centro", Vector3(520.69, 34.41, 176.62), Vector3(0.292, 0, -0.956), 9.0],
	"azoteas_sagrada": ["sagrada_f", Vector3(-44.74, 23.85, 125.25), Vector3(1, 0, 0), 9.0, "vault"],
}
## los que pasa el verificador en los sitios que no son "centro"
const EN_SITIOS := ["truco_triple_cork", "truco_triple_full", "truco_doble_cork", "truco_cork_1440", "truco_cuadruple_gainer"]
const SIN_CUADRUPLE := ["sagrada", "azoteas_centro", "azoteas_sagrada"]            # caída de unos 10 m: el cuádruple no cabe

## medido por el verificador (toma 1; las tres tomas dan lo mismo salvo que se diga)
const MEDIDO := {
	"truco_doble_gainer": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [222, "Double Gainer"], [222, "Safety Roll"], [222, "cae:perfect"]]},
	"truco_triple_gainer": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [222, "Triple Gainer"], [222, "Safety Roll"], [222, "cae:perfect"]]},
	"truco_cuadruple_gainer": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [222, "Quadruple Gainer"], [222, "Safety Roll"], [222, "cae:perfect"]]},   # ¡las tomas no dan los mismos hitos!
	"truco_doble_front": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Double Front"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_triple_front": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Triple Front"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_cuadruple_front": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Quadruple Front"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_triple_sideflip": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Triple Sideflip"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_piru_720": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Piru 720"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_full_in": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Full In"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_double_full": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Double Full"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_triple_full_in": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Triple Full In"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_triple_full": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Triple Full"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_cork_1080": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Cork 1080"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_cork_1440": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Cork 1440"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_doble_cork": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Double Cork"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_triple_cork": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Triple Cork"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_front_double_full": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Front Double Full"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_triple_arabian": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Triple Arabian"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_doble_aerial": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [223, "Double Aerial"], [223, "Safety Roll"], [223, "cae:perfect"]]},
	"truco_triple_cork@sagrada": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [199, "Triple Cork"], [199, "Safety Roll"], [199, "cae:perfect"]]},
	"truco_triple_full@sagrada": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [199, "Triple Full"], [199, "Safety Roll"], [199, "cae:perfect"]]},
	"truco_doble_cork@sagrada": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [199, "Double Cork"], [199, "Safety Roll"], [199, "cae:perfect"]]},
	"truco_cork_1440@sagrada": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [199, "Cork 1440"], [199, "Safety Roll"], [199, "cae:perfect"]]},
	"truco_cuadruple_gainer@sagrada": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [199, "cae:crash"]]},
	"truco_triple_cork@sagrada2": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [225, "Triple Cork"], [225, "Safety Roll"], [225, "cae:perfect"]]},
	"truco_triple_full@sagrada2": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [225, "Triple Full"], [225, "Safety Roll"], [225, "cae:perfect"]]},
	"truco_doble_cork@sagrada2": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [225, "Double Cork"], [225, "Safety Roll"], [225, "cae:perfect"]]},
	"truco_cork_1440@sagrada2": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [225, "Cork 1440"], [225, "Safety Roll"], [225, "cae:perfect"]]},
	"truco_cuadruple_gainer@sagrada2": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [225, "Quadruple Gainer"], [225, "Safety Roll"], [225, "cae:perfect"]]},
	"wallrun_batllo": {"f_ini": 11, "f_fin": 205, "hitos": [[89, "despega"], [90, "Wall Run"], [166, "cae:perfect"]]},
	"wallgainer_batllo": {"f_ini": 11, "f_fin": 201, "hitos": [[89, "despega"], [90, "Wall Run"], [110, "Wall Jump"], [189, "Wall Gainer"], [189, "cae:perfect"]]},
	"walljump_gracia": {"f_ini": 11, "f_fin": 249, "hitos": [[84, "despega"], [85, "Wall Run"], [108, "Wall Jump"], [142, "cae:perfect"]]},
	"vault_banco_gracia": {"f_ini": 7, "f_fin": 163, "hitos": [[66, "despega"], [66, "Speed Vault"], [112, "cae:perfect"]]},
	"kong_banco_gracia": {"f_ini": 7, "f_fin": 166, "hitos": [[66, "despega"], [66, "Double Kong"], [126, "cae:perfect"]]},
	"precision_mesa": {"f_ini": 7, "f_fin": 199, "hitos": [[54, "despega"], [93, "Precision Jump"], [131, "despega"], [152, "cae:perfect"]]},
	"trepa_batllo": {"f_ini": 7, "f_fin": 206, "hitos": [[18, "despega"], [39, "Cat Leap"], [54, "Climb Up"], [106, "Speed Climb"], [144, "Climb Up"]]},
	"esprint_freno": {"f_ini": 9, "f_fin": 190, "hitos": []},
	"pivote": {"f_ini": 9, "f_fin": 393, "hitos": []},
	"recorte": {"f_ini": 9, "f_fin": 299, "hitos": []},
	"salto_largo": {"f_ini": 9, "f_fin": 299, "hitos": [[152, "despega"], [199, "Long Jump"], [199, "cae:perfect"]]},
	"caida_kipup": {"f_ini": 21, "f_fin": 259, "hitos": [[21, "despega"], [59, "cae:crash"], [130, "Kip-up"]]},
	"kong_moto_espanya": {"f_ini": 7, "f_fin": 199, "hitos": [[64, "despega"], [64, "Kong Vault"], [151, "Precision Jump"], [151, "cae:perfect"], [160, "despega"], [163, "cae:perfect"], [171, "despega"], [173, "cae:perfect"], [181, "despega"], [183, "cae:perfect"], [190, "despega"], [193, "cae:perfect"], [199, "despega"]]},
	"reverso_moto_espanya": {"f_ini": 7, "f_fin": 199, "hitos": [[70, "despega"], [70, "Reverse Vault"], [114, "Precision Jump"], [114, "One-Leg Landing"], [114, "cae:perfect"], [120, "despega"], [140, "cae:perfect"]]},
	"trepa_venecianes": {"f_ini": 7, "f_fin": 286, "hitos": [[18, "despega"], [39, "Cat Leap"], [54, "Climb Up"], [106, "Speed Climb"], [137, "Climb Up"], [189, "Rail Vault"]]},
	"cadena": {"f_ini": 27, "f_fin": 325, "hitos": [[27, "despega"], [30, "Bar Catch"], [58, "Lache"], [84, "Bar Catch"], [112, "Lache"], [138, "Bar Catch"], [166, "Lache"], [192, "Bar Catch"], [220, "Lache"], [246, "Bar Catch"], [274, "Lache"], [326, "Precision Jump"], [326, "cae:perfect"]]},
	"viga": {"f_ini": 27, "f_fin": 416, "hitos": [[129, "Rail Balance"], [392, "despega"], [414, "cae:perfect"]]},
	"wallrun_catedral": {"f_ini": 11, "f_fin": 249, "hitos": [[97, "despega"], [98, "Wall Run"], [172, "cae:perfect"]]},
	"walljump_catedral": {"f_ini": 11, "f_fin": 249, "hitos": [[97, "despega"], [98, "Wall Run"], [121, "Wall Jump"], [200, "Safety Roll"], [200, "cae:perfect"]]},
	"wallgainer_catedral": {"f_ini": 11, "f_fin": 249, "hitos": [[97, "despega"], [98, "Wall Run"], [118, "Wall Jump"], [196, "Wall Gainer"], [196, "cae:perfect"]]},
	"vault_banco_catedral": {"f_ini": 7, "f_fin": 199, "hitos": [[66, "despega"], [66, "Speed Vault"], [111, "cae:perfect"]]},
	"kong_banco_catedral": {"f_ini": 7, "f_fin": 177, "hitos": [[66, "despega"], [66, "Double Kong"], [126, "cae:perfect"]]},
	"kongup_coche": {"f_ini": 7, "f_fin": 199, "hitos": [[62, "despega"], [62, "Kong Up"], [127, "despega"], [150, "cae:perfect"]]},
	"thief_mesa": {"f_ini": 7, "f_fin": 199, "hitos": [[79, "despega"], [79, "Speed Vault"], [123, "Precision Jump"], [123, "One-Leg Landing"], [123, "cae:perfect"], [146, "despega"], [165, "cae:perfect"]]},   # ¡las tomas no dan los mismos hitos!
	"trepa_catedral": {"f_ini": 7, "f_fin": 198, "hitos": [[18, "despega"], [39, "Cat Leap"], [54, "Speed Climb"], [85, "Climb Up"], [137, "Rail Vault"]]},
	"truco_triple_cork@arc": {"f_ini": 6, "f_fin": 329, "hitos": [[85, "despega"], [230, "Triple Cork"], [230, "Safety Roll"], [230, "cae:perfect"]]},
	"truco_triple_full@arc": {"f_ini": 7, "f_fin": 329, "hitos": [[85, "despega"], [230, "Triple Full"], [230, "Safety Roll"], [230, "cae:perfect"]]},
	"truco_doble_cork@arc": {"f_ini": 7, "f_fin": 329, "hitos": [[85, "despega"], [230, "Double Cork"], [230, "Safety Roll"], [230, "cae:perfect"]]},
	"truco_cork_1440@arc": {"f_ini": 7, "f_fin": 329, "hitos": [[85, "despega"], [230, "Cork 1440"], [230, "Safety Roll"], [230, "cae:perfect"]]},
	"truco_cuadruple_gainer@arc": {"f_ini": 7, "f_fin": 329, "hitos": [[85, "despega"], [230, "Quadruple Gainer"], [230, "Safety Roll"], [230, "cae:perfect"]]},
	"truco_triple_cork@eix": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [246, "Triple Cork"], [246, "Safety Roll"], [246, "cae:perfect"]]},
	"truco_triple_full@eix": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [246, "Triple Full"], [246, "Safety Roll"], [246, "cae:perfect"]]},
	"truco_doble_cork@eix": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [246, "Double Cork"], [246, "Safety Roll"], [246, "cae:perfect"]]},
	"truco_cork_1440@eix": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [246, "Cork 1440"], [246, "Safety Roll"], [246, "cae:perfect"]]},
	"truco_cuadruple_gainer@eix": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [246, "Quadruple Gainer"], [246, "Safety Roll"], [246, "cae:perfect"]]},
	"truco_triple_cork@azoteas_centro": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [206, "Triple Cork"], [206, "Safety Roll"], [206, "cae:perfect"]]},
	"truco_triple_full@azoteas_centro": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [206, "Triple Full"], [206, "Safety Roll"], [206, "cae:clean"]]},
	"truco_doble_cork@azoteas_centro": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [206, "Double Cork"], [206, "Safety Roll"], [206, "cae:perfect"]]},
	"truco_cork_1440@azoteas_centro": {"f_ini": 7, "f_fin": 329, "hitos": [[90, "despega"], [90, "Reverse Vault"], [206, "Cork 1440"], [206, "Safety Roll"], [206, "cae:perfect"]]},
	"truco_triple_cork@azoteas_sagrada": {"f_ini": 7, "f_fin": 329, "hitos": [[94, "despega"], [94, "Reverse Vault"], [222, "Triple Cork"], [222, "Safety Roll"], [222, "cae:perfect"], [259, "despega"], [259, "Speed Vault"], [309, "cae:perfect"]]},   # ¡las tomas no dan los mismos hitos!
	"truco_triple_full@azoteas_sagrada": {"f_ini": 7, "f_fin": 329, "hitos": [[93, "despega"], [93, "Reverse Vault"], [218, "Triple Full"], [218, "Safety Roll"], [218, "cae:perfect"], [245, "cae:perfect"]]},   # ¡las tomas no dan los mismos hitos!
	"truco_doble_cork@azoteas_sagrada": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [216, "Double Cork"], [216, "Safety Roll"], [216, "cae:perfect"], [242, "cae:perfect"]]},
	"truco_cork_1440@azoteas_sagrada": {"f_ini": 7, "f_fin": 329, "hitos": [[91, "despega"], [91, "Reverse Vault"], [216, "Cork 1440"], [216, "Safety Roll"], [216, "cae:perfect"], [243, "cae:perfect"]]},   # ¡las tomas no dan los mismos hitos!
	"vault_mesa": {"f_ini": 7, "f_fin": 199, "hitos": [[79, "despega"], [79, "Speed Vault"], [123, "Precision Jump"], [123, "One-Leg Landing"], [123, "cae:perfect"], [146, "despega"], [165, "cae:perfect"]]},   # ¡las tomas no dan los mismos hitos!
	"wall_doble_cork_catedral": {"f_ini": 11, "f_fin": 249, "hitos": [[98, "despega"], [99, "Wall Run"], [119, "Wall Jump"], [197, "Double Cork"], [197, "cae:perfect"]]},
	"wall_doble_gainer_catedral": {"f_ini": 11, "f_fin": 249, "hitos": [[98, "despega"], [99, "Wall Run"], [119, "Wall Jump"], [197, "Double Gainer"], [197, "cae:perfect"]]},
	"wall_full_catedral": {"f_ini": 11, "f_fin": 249, "hitos": [[98, "despega"], [99, "Wall Run"], [119, "Wall Jump"], [197, "Wall Full"], [197, "cae:perfect"]]},
	"wall_doble_front_catedral": {"f_ini": 11, "f_fin": 249, "hitos": [[98, "despega"], [99, "Wall Run"], [119, "Wall Jump"], [197, "Double Front"], [197, "cae:perfect"]]},
	"heroe_catedral": {"f_ini": 7, "f_fin": 457, "hitos": [[34, "despega"], [34, "Turn Vault"], [280, "Frontflip"], [280, "cae:perfect"], [375, "Hero Landing"]]},
	"heroe_triple_full": {"f_ini": 7, "f_fin": 457, "hitos": [[34, "despega"], [34, "Turn Vault"], [280, "Triple Full"], [280, "cae:perfect"], [375, "Hero Landing"]]},
	"heroe_triple_cork": {"f_ini": 7, "f_fin": 457, "hitos": [[34, "despega"], [34, "Turn Vault"], [280, "Triple Cork"], [280, "cae:perfect"], [375, "Hero Landing"]]},
	"heroe_cuadruple": {"f_ini": 7, "f_fin": 457, "hitos": [[34, "despega"], [34, "Turn Vault"], [280, "Quadruple Backflip"], [280, "cae:perfect"], [375, "Hero Landing"]]},
	"coreo_azotea_plaza": {"f_ini": 7, "f_fin": 399, "hitos": [[90, "despega"], [90, "Reverse Vault"], [222, "Triple Full"], [222, "Safety Roll"], [222, "cae:perfect"], [297, "despega"], [342, "Cork"], [342, "cae:perfect"]]},   # ¡las tomas no dan los mismos hitos!
	"coreo_muro_catedral": {"f_ini": 11, "f_fin": 329, "hitos": [[97, "despega"], [98, "Wall Run"], [118, "Wall Jump"], [196, "Double Cork"], [196, "cae:perfect"], [243, "despega"], [243, "Perfect Bonus"], [285, "Webster"], [285, "cae:perfect"]]},
	"coreo_torre": {"f_ini": 7, "f_fin": 457, "hitos": [[34, "despega"], [34, "Turn Vault"], [280, "Triple Full"], [280, "cae:perfect"], [375, "Hero Landing"]]},
	"coreo_barras": {"f_ini": 11, "f_fin": 401, "hitos": [[19, "despega"], [19, "Stride"], [22, "Bar Catch"], [45, "Lache"], [72, "Bar Catch"], [93, "Lache"], [120, "Bar Catch"], [141, "Lache"], [168, "Bar Catch"], [189, "Lache"], [216, "Bar Catch"], [237, "Fly Away"], [288, "Ledge Backflip"], [288, "cae:perfect"]]},
	"wall_doble_cork_batllo": {"f_ini": 11, "f_fin": 201, "hitos": [[89, "despega"], [90, "Wall Run"], [110, "Wall Jump"], [189, "Double Cork"], [189, "cae:perfect"]]},
	"coreo_batllo": {"f_ini": 11, "f_fin": 539, "hitos": [[89, "despega"], [90, "Wall Run"], [113, "Wall Jump"], [173, "Cat Leap"], [188, "Climb Up"], [240, "Rail Vault"], [313, "despega"], [353, "Precision Jump"], [362, "despega"], [448, "Double Gainer"], [448, "Safety Roll"], [448, "cae:perfect"]]},
	"heroe_palau": {"f_ini": 7, "f_fin": 469, "hitos": [[52, "despega"], [52, "Turn Vault"], [271, "Frontflip"], [271, "cae:perfect"], [366, "Hero Landing"]]},
	"tobogan": {"f_ini": 0, "f_fin": 579, "hitos": []},
	"truco_cuadruple_gainer@azoteas_sagrada": {"f_ini": 7, "f_fin": 329, "hitos": [[94, "despega"], [94, "Reverse Vault"], [222, "Triple Gainer"], [222, "Safety Roll"], [222, "cae:sloppy"], [259, "despega"], [259, "Speed Vault"], [309, "cae:perfect"]]},
	"esprint_freno_espanya": {"f_ini": 0, "f_fin": 191, "hitos": [[2, "cae:perfect"]]},   # ¡las tomas no dan los mismos hitos!
	"pivote_espanya": {"f_ini": 0, "f_fin": 419, "hitos": [[1, "cae:perfect"]]},
}

static func nombres() -> Array:
	var l: Array = SITIO.keys()
	l.append_array(TRUCOS.keys())
	for sitio: String in BORDES:
		if sitio != "centro":
			for t: String in EN_SITIOS:
				if not (t == "truco_cuadruple_gainer" and sitio in SIN_CUADRUPLE):
					l.append(t + "@" + sitio)
	return l

static func barrio_de(n: String) -> String:
	if n.contains("@"):
		return String(BORDES[n.get_slice("@", 1)][0]) if BORDES.has(n.get_slice("@", 1)) else ""
	if TRUCOS.has(n): return String(BORDES.centro[0])
	return String(SITIO[n][0]) if SITIO.has(n) else ""

static func limpia(i: InputIntent) -> void:
	i.move = Vector2.ZERO; i.sprint = false; i.jump_held = false; i.tuck = false; i.action_held = false
	i.rot = Vector2.ZERO; i.twist = 0.0; i.twist_held = false; i.stick_twist = false; i.grab_held = false
	i.kong_hold = false; i.flip_held = false; i.skill_hold = false; i.salto_dedo = false

## joystick hacia una dirección del mundo, con la cámara del juego puesta en `yaw`
static func hacia(i: InputIntent, pl: PlayerController, yaw: float, w: Vector3, mag := 1.0) -> void:
	pl.camera_yaw = yaw
	w.y = 0.0
	if w.length() < 0.001:
		i.move = Vector2.ZERO
		return
	w = w.normalized()
	i.move = Vector2(w.x * cos(yaw) - w.z * sin(yaw), -w.x * sin(yaw) - w.z * cos(yaw)) * mag

static func _yaw(d: Vector3) -> float:
	return atan2(-d.x, -d.z)

static func _r(barrio: String, pos: Vector3, dir: Vector3, frames: int, espera: Array, mando: Callable, mas := {}) -> Dictionary:
	var r := {"barrio": barrio, "pos": pos, "dir": dir.normalized(), "frames": frames, "espera": espera, "mando": mando, "auto": true, "asiste": 2,
		"ajustes": {}, "f_ini": 0, "f_fin": frames, "hitos": []}
	r.merge(mas, true)
	return r

static func receta(n: String, run: BcnRun, _pl: PlayerController) -> Dictionary:
	var b := barrio_de(n)
	var r := {}
	var base := n.get_slice("@", 0)
	if TRUCOS.has(base):
		var sitio := n.get_slice("@", 1) if n.contains("@") else "centro"
		if BORDES.has(sitio):
			r = truco_en(sitio, TRUCOS[base][0], [TRUCOS[base][1], "Safety Roll"])
	else:
		match n:
			"cadena": r = _cadena(b, run.distrito.man.cadenas, Vector3(54.59, 6.59, 131.38))
			"viga": r = _viga(b, run.distrito.man.vigas, Vector3(14.6, 17.51, 121.24))
			"tobogan": r = _tobogan(b, run, 0)
			"wallrun_batllo": r = _pared(b, Vector3(-14.88, 4.34, -293.82), Vector3(1, 0, -0.03), Vector3(0.03, 0, 1), "run")
			"wallgainer_batllo": r = _pared(b, Vector3(-14.88, 4.34, -293.82), Vector3(1, 0, -0.03), Vector3(0.03, 0, 1), "gainer")
			"walljump_gracia": r = _pared(b, Vector3(89.67, 2.95, -233.68), Vector3(-1, 0, 0), Vector3(0, 0, -1), "salto")
			"wall_doble_cork_catedral": r = _pared(b, Vector3(340.13, 0.63, -18.63), Vector3(-0.94, 0, -0.34), Vector3(0.34, 0, -0.94), "truco", [CK, CK], ["Wall Run", "Wall Jump", "Double Cork"])
			"wall_doble_gainer_catedral": r = _pared(b, Vector3(340.13, 0.63, -18.63), Vector3(-0.94, 0, -0.34), Vector3(0.34, 0, -0.94), "truco", [B, B], ["Wall Run", "Wall Jump", "Double Gainer"])
			"wall_full_catedral": r = _pared(b, Vector3(340.13, 0.63, -18.63), Vector3(-0.94, 0, -0.34), Vector3(0.34, 0, -0.94), "truco", [B, L, L], ["Wall Run", "Wall Jump", "Wall Full"])
			"wall_doble_front_catedral": r = _pared(b, Vector3(340.13, 0.63, -18.63), Vector3(-0.94, 0, -0.34), Vector3(0.34, 0, -0.94), "truco", [F, F], ["Wall Run", "Wall Jump", "Double Front"])
			"wall_doble_cork_batllo": r = _pared(b, Vector3(-14.88, 4.34, -293.82), Vector3(1, 0, -0.03), Vector3(0.03, 0, 1), "truco", [CK, CK], ["Wall Run", "Wall Jump", "Double Cork"])
			"heroe_catedral": r = _heroe(b, Vector3(394.23, 58.43, 133.37), Vector3(1, 0, 0), [], ["Hero Landing"])
			"heroe_triple_full", "coreo_torre": r = _heroe(b, Vector3(394.23, 58.43, 133.37), Vector3(1, 0, 0), [B, B, B, L, L, L, L], ["Triple Full", "Hero Landing"])
			"heroe_triple_cork": r = _heroe(b, Vector3(394.23, 58.43, 133.37), Vector3(1, 0, 0), [CK, CK, CK], ["Triple Cork", "Hero Landing"])
			"heroe_cuadruple": r = _heroe(b, Vector3(394.23, 58.43, 133.37), Vector3(1, 0, 0), [B, B, B, B, B], ["Quadruple Backflip", "Hero Landing"])
			"heroe_palau": r = _heroe(b, Vector3(-31.4, 92.02, 430.35), Vector3(0, 0, 1), [], ["Hero Landing"])
			"coreo_azotea_plaza": r = _coreo_azotea()
			"coreo_batllo": r = _coreo_batllo(b)
			"coreo_barras": r = _coreo_barras(b, run.distrito.man.cadenas, Vector3(54.59, 6.59, 131.38))
			"coreo_muro_catedral": r = _coreo_muro(b, Vector3(340.13, 0.63, -18.63), Vector3(-0.94, 0, -0.34), Vector3(0.34, 0, -0.94))
			"wallrun_catedral": r = _pared(b, Vector3(340.13, 0.63, -18.63), Vector3(-0.94, 0, -0.34), Vector3(0.34, 0, -0.94), "run")
			"walljump_catedral": r = _pared(b, Vector3(340.13, 0.63, -18.63), Vector3(-0.94, 0, -0.34), Vector3(0.34, 0, -0.94), "salto")
			"wallgainer_catedral": r = _pared(b, Vector3(340.13, 0.63, -18.63), Vector3(-0.94, 0, -0.34), Vector3(0.34, 0, -0.94), "gainer")
			"vault_banco_gracia": r = _paso(b, Vector3(-9.46, 1.83, -179.35), Vector3(-0.004, 0, -1), 7.55, "vault", ["Speed Vault"])
			"kong_banco_gracia": r = _paso(b, Vector3(-9.46, 1.83, -179.35), Vector3(-0.004, 0, -1), 7.55, "kong", ["Double Kong"])
			"precision_mesa": r = _paso(b, Vector3(-115.26, 3.6, -275.04), Vector3(0.999, 0, 0.051), 6.44, "salto", ["Precision Jump"])
			"vault_banco_catedral": r = _paso(b, Vector3(360.28, -0.37, 22.03), Vector3(0.407, 0, -0.913), 7.55, "vault", ["Speed Vault"])
			"kong_banco_catedral": r = _paso(b, Vector3(360.28, -0.37, 22.03), Vector3(0.407, 0, -0.913), 7.55, "kong", ["Double Kong"])
			"kongup_coche": r = _paso(b, Vector3(373.86, 0.27, 39.76), Vector3(-0.667, 0, 0.745), 7.09, "kong", ["Kong Up"])
			"vault_mesa": r = _paso(b, Vector3(283.47, 0.15, 22.13), Vector3(0.575, 0, -0.818), 6.06, "thief", ["Speed Vault", "Precision Jump"])
			"kong_moto_espanya": r = _paso(b, Vector3(-82.82, -6.44, -350.29), Vector3(-0.898, 0, 0.441), 7.34, "kong", ["Kong Vault"])
			"reverso_moto_espanya": r = _paso(b, Vector3(-82.82, -6.44, -350.29), Vector3(-0.898, 0, 0.441), 7.34, "vault", ["Reverse Vault"])
			"trepa_batllo": r = _trepa(b, Vector3(-12.59, 4.36, -288.01), Vector3(0.02, 0, 1), 8.41, 250)
			"trepa_catedral": r = _trepa(b, Vector3(341.34, 0.06, 12.85), Vector3(0.02, 0, 1), 3.11, 240)
			"trepa_venecianes": r = _trepa(b, Vector3(-16.83, -4.35, -248.5), Vector3(-1, 0, 0.02), 0.59, 300)
			"esprint_freno": r = _esprint(b, Vector3(44.0, 3.75, -290.0), Vector3(0, 0, 1), "freno")
			"salto_largo": r = _esprint(b, Vector3(44.0, 3.75, -290.0), Vector3(0, 0, 1), "salto")
			"pivote": r = _esprint(b, Vector3(44.0, 3.75, -290.0), Vector3(0, 0, 1), "vuelta")
			"recorte": r = _esprint(b, Vector3(44.0, 3.75, -290.0), Vector3(0, 0, 1), "recorte")
			"esprint_freno_espanya": r = _esprint(b, Vector3(-63.0, -5.29, -358.0), Vector3(1, 0, 0), "freno")
			"pivote_espanya": r = _esprint(b, Vector3(-63.0, -5.29, -358.0), Vector3(1, 0, 0), "vuelta")
			"caida_kipup": r = _kipup(b, Vector3(44.0, 3.75, -270.0), Vector3(0, 0, 1))
	if not r.is_empty() and MEDIDO.has(n):
		r.merge(MEDIDO[n], true)
	return r

# ------------------------------------------------------------------ TRUCOS GRANDES
## Truco a la carta desde un borde de BORDES: `gestos` = lista de Vector2 (ver TRUCOS), `espera` = nombres que tiene que dar el juego.
static func truco(gestos: Array, espera: Array, cada := 7) -> Dictionary:
	return truco_en("centro", gestos, espera, cada)

static func truco_en(sitio: String, gestos: Array, espera: Array, cada := 7) -> Dictionary:
	var borde: Array = BORDES[sitio]
	var pos: Vector3 = borde[1]
	var d: Vector3 = (borde[2] as Vector3).normalized()
	var carrera: float = borde[3]
	var yaw := _yaw(d)
	var e := {"j": -1, "a": -1, "cayo": -1}
	var sigue: String = borde[4] if borde.size() > 4 else ""
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		var x := carrera - (pl.global_position - pos).dot(d)
		i.move = Vector2(0, 1); i.sprint = true
		if e.a >= 0 and e.cayo < 0 and pl.state in [S.GROUND, S.ROLL]: e.cayo = f
		if sigue == "vault" and e.cayo >= 0 and pl.state == S.GROUND:
			i.vault_pressed = (f - int(e.cayo)) % 12 == 0           # al otro lado hay un pretil: lo pasa y sigue
		if e.j < 0 and x < 0.75 and pl.state == S.GROUND:
			e.j = f; i.jump_pressed = true
		if e.j >= 0:
			i.jump_held = f - int(e.j) < 14
			if e.a < 0 and pl.state == S.AIR: e.a = f
			if e.a >= 0:
				var k := f - int(e.a) - 1
				if k >= 0 and k % cada == 0 and k / cada < gestos.size(): i.flick = gestos[k / cada]
			i.tuck = pl.state == S.AIR
	return _r(String(borde[0]), pos, d, 330, espera, mando, {"auto": false, "ajustes": {"trick_controls": 1}})

# ------------------------------------------------------------------ MUROS, MOBILIARIO Y FACHADAS
## Carrera por una pared de verdad. `w` = punto de la pared a ras de suelo donde empieza a correr por ella, `n` = normal hacia fuera,
## `t` = sentido de la carrera. Sale 7 m antes, a 62 cm de la pared, esprintando recto; al llegar a `w` salta manteniendo SALTO.
## modo: "run" (la recorre hasta que se acaba) · "salto" (a los 0,35 s, SALTO otra vez = Wall Jump) · "gainer" (a los 0,3 s, gesto ↓ =
## Wall Jump + mortal atrás agrupado = Wall Gainer). Después sigue esprintando.
## "truco": como "gainer" pero con la lista `gestos` (uno cada 7 fotogramas desde que suelta la pared; ver TRUCOS) y trick_controls = 1.
static func _pared(b: String, w: Vector3, n: Vector3, t: Vector3, modo: String, gestos := [], espera := []) -> Dictionary:
	n = n.normalized(); t = t.normalized()
	var pos := w + n * 0.62 - t * 7.0 + Vector3.UP * 0.06
	var yaw := _yaw(t)
	var e := {"p": false, "s": -1}
	if modo == "gainer": gestos = [B]
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 4: return
		var z := (pl.global_position - w).dot(t)
		hacia(i, pl, yaw, t - n * (0.12 if e.p and e.s < 0 else 0.0)); i.sprint = true
		var ya: bool = pl.state == S.WALLRUN and pl.state_time > (0.35 if modo == "salto" else 0.3) and e.s < 0 and modo != "run"
		i.jump_pressed = (not e.p and z > 0.15) or (ya and modo == "salto")
		if ya: e.s = f
		if e.s >= 0 and modo != "salto":
			var k := f - int(e.s)
			if k % 7 == 0 and k / 7 < gestos.size(): i.flick = gestos[k / 7]
		e.p = e.p or i.jump_pressed
		i.jump_held = e.p
		i.tuck = modo in ["gainer", "truco"] and e.s >= 0 and pl.state == S.AIR
	var esp := {"run": ["Wall Run"], "salto": ["Wall Run", "Wall Jump"], "gainer": ["Wall Run", "Wall Jump", "Wall Gainer"], "truco": espera}
	return _r(b, pos, t, 250, esp[modo], mando, {"ajustes": {"trick_controls": 1}} if modo == "truco" else {})

## Paso por encima de un mueble de la calle. Sale de `pos` hacia `d`; el frente del obstáculo está a `frente` m.
## modo: "kong" (esprint con SALTO mantenido: sale solo al llegar) · "vault" (esprint y VAULT a 2,4 m) · "salto" (esprint y SALTO a 2 m:
## cae encima a pies juntos) · "thief" (trote, parkour manual, joystick derecho ↗ y VAULT a 1 m). Después sigue corriendo.
static func _paso(b: String, pos: Vector3, d: Vector3, frente: float, modo: String, esp: Array) -> Dictionary:
	d = d.normalized()
	var yaw := _yaw(d)
	var e := {"v": false, "p": false}
	var trote := modo == "thief"
	var mando := func(i: InputIntent, _f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		var x := frente - (pl.global_position - pos).dot(d)
		hacia(i, pl, yaw, d, 0.8 if trote else 1.0); i.sprint = not trote
		e.v = e.v or pl.state == S.VAULT
		match modo:
			"kong": i.kong_hold = not e.v
			"vault":
				i.vault_pressed = not e.p and x < 2.4; e.p = e.p or i.vault_pressed
			"salto":
				i.jump_pressed = not e.p and x < 2.0; e.p = e.p or i.jump_pressed
			"thief":
				i.rot = Vector2(0.7, 0.7) if x < 1.9 and not e.p else Vector2.ZERO
				i.vault_pressed = not e.p and x < 1.05; e.p = e.p or i.vault_pressed
	return _r(b, pos, d, 200, esp, mando, {"auto": modo != "thief"})

## Fachada con subida (man.subidas): llega corriendo, se lanza al muro y lo trepa con la palanca arriba y SALTO a ritmo; arriba sigue andando.
static func _trepa(b: String, pos: Vector3, d: Vector3, techo: float, frames: int) -> Dictionary:
	d = d.normalized()
	var yaw := _yaw(d)
	var e := {"arriba": false}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		e.arriba = e.arriba or (pl.global_position.y > techo - 0.3 and pl.is_on_floor())
		i.move = Vector2(0, 1); i.sprint = f < 40
		if not e.arriba:
			i.jump_pressed = f % 26 == 12 or f % 26 == 13
			i.jump_held = i.jump_pressed
	return _r(b, pos, d, frames, ["Cat Leap|Ledge Grab|Wall Climb", "Climb Up"], mando)

# ------------------------------------------------------------------ CALLE Y AZOTEAS
## Carrera en una recta despejada. `modo`: "freno" (arranca de parado, esprint y frena hasta pararse) · "salto" (esprint y salto de
## longitud) · "vuelta" (esprint y media vuelta en seco: pivote con derrape, y vuelve esprintando) · "recorte" (esprint y recorte de 90°).
## En r.visto queda lo medido: "~Sprint" (llegó al 95 % de la velocidad de esprint), "~Parado", "~Pivote", "~Derrape", y las velocidades.
static func _esprint(b: String, pos: Vector3, d: Vector3, modo: String) -> Dictionary:
	d = d.normalized()
	var yaw := _yaw(d)
	var visto := {"~Sprint": false, "~Parado": false, "~Pivote": false, "~Derrape": false, "vmax": 0.0, "m_esprint": 0.0, "m_frenada": 0.0}
	var e := {"fase": 0, "t": 0, "x1": 0.0}
	var izq := Vector3(d.z, 0, -d.x)                             # 90° a la izquierda del rumbo
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 2: return
		var x := (pl.global_position - pos).dot(d)
		var v := pl.speed()
		visto.vmax = maxf(float(visto.vmax), v)
		if v >= pl.t.sprint_speed * 0.95 and not visto["~Sprint"]:
			visto["~Sprint"] = true; visto.m_esprint = snappedf(x, 0.1)
		visto["~Pivote"] = visto["~Pivote"] or pl.pivote.activo
		visto["~Derrape"] = visto["~Derrape"] or (pl.pivote.activo and pl.pivote.derrape)
		e.t += 1
		match int(e.fase):
			0:
				hacia(i, pl, yaw, d); i.sprint = true
				if x > (18.0 if modo == "freno" else 14.0): e.fase = 1; e.t = 0; e.x1 = x
			1:
				if modo == "freno":
					if v < 0.15 and not visto["~Parado"]:
						visto["~Parado"] = true; visto.m_frenada = snappedf(x - float(e.x1), 0.1)
				elif modo == "salto":
					hacia(i, pl, yaw, d); i.sprint = true
					i.jump_pressed = e.t == 1
					i.jump_held = e.t < 12
					if e.t > 20 and pl.state == S.GROUND: e.fase = 2; e.t = 0
				elif modo == "vuelta":
					hacia(i, pl, yaw, -d); i.sprint = true
				else:
					hacia(i, pl, yaw, izq); i.sprint = true
			2:
				hacia(i, pl, yaw, d); i.sprint = true
	var esp := {"freno": ["~Sprint", "~Parado"], "salto": ["Long Jump|Long Stride"], "vuelta": ["~Sprint", "~Pivote", "~Derrape"], "recorte": ["~Sprint", "~Pivote"]}
	return _r(b, pos, d, {"freno": 330, "salto": 300, "vuelta": 420, "recorte": 300}[modo], esp[modo], mando, {"visto": visto})

## Caída y recuperación: mortal adelante de parado sin agruparse (ayuda de rotación a 0) = cae mal (bail); SALTO en el suelo = kip-up.
static func _kipup(b: String, pos: Vector3, d: Vector3) -> Dictionary:
	var yaw := _yaw(d)
	var e := {"cae": -1, "kip": false}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 4: return
		if e.cae < 0:
			i.jump_pressed = f == 4
			i.jump_held = true
			i.flick = Vector2(0, 1) if f == 6 else Vector2.ZERO
			if pl.state == S.CRASH: e.cae = f
		else:
			i.jump_pressed = f == int(e.cae) + 25
			e.kip = e.kip or pl.state == S.SKILL
			if e.kip and pl.state == S.GROUND:
				i.move = Vector2(0, 1); i.sprint = true          # ya de pie: sale corriendo
	return _r(b, pos, d, 260, ["Kip-up"], mando, {"asiste": 0, "cae": true, "ajustes": {"trick_controls": 0}})

static func _mas_cerca(l: Array, q: Vector3) -> Array:
	var m := []
	var dm := INF
	for z: Array in l:
		var dd := Vector3(z[0], z[1], z[2]).distance_to(q)
		if dd < dm: dm = dd; m = z
	return m

## De azotea a azotea por las barras tendidas sobre la calle (man.cadenas): salta a la primera, se balancea y va soltando de una a otra.
static func _cadena(b: String, cadenas: Array, cerca: Vector3) -> Dictionary:
	var z := _mas_cerca(cadenas, cerca)
	var o := Vector3(z[0], z[1], z[2])
	var d := Vector3(z[3], 0, z[4]).normalized()
	var hueco: float = z[5]
	var yaw := _yaw(d)
	var pos := o - d * 0.12 + Vector3.UP * 0.96
	var e := {"fin": false}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 20: return
		e.fin = e.fin or ((pl.global_position - o).dot(d) > hueco - 0.3 and pl.state in [S.GROUND, S.ROLL] and pl.global_position.y > float(z[6]) - 0.4)
		if e.fin: return
		i.move = Vector2(0, 1)
		var hg: bool = pl.state == S.HANG and pl.hang.get("bar", false)
		i.jump_pressed = (pl.state == S.GROUND and f == 26) or (hg and pl.state_time > 0.3 and float(pl.hang.phi) > 0.5 and float(pl.hang.omega) > 0.3) or (pl.state == S.HANG and not hg and f % 20 == 0)
		i.jump_held = pl.state == S.AIR
		i.grab_pressed = pl.state == S.AIR and f % 3 == 0
		i.grab_held = pl.state == S.AIR
	print("RecetasBcn cadena: sale de ", pos, " rumbo ", d, " hueco ", hueco, " m, ", z[8], " barras a y ", z[7], ", llega a y ", z[6])
	return _r(b, pos, d, 480, ["Bar Catch", "Lache"], mando, {"llega": o + d * hueco})

## Viga entre dos azoteas (man.vigas): la cruza andando en equilibrio.
static func _viga(b: String, vigas: Array, cerca: Vector3) -> Dictionary:
	var z := _mas_cerca(vigas, cerca)
	var d := Vector3(z[3], 0, z[4]).normalized()
	var largo: float = z[5]
	var a := Vector3(z[0], z[1], z[2]) - d * (largo * 0.5 + 0.1)
	var yaw := _yaw(d)
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 20: return
		if (pl.global_position - a).dot(d) < largo + 1.0:
			i.move = Vector2(0, 0.45)
	print("RecetasBcn viga: sale de ", a, " rumbo ", d, " largo ", largo, " m")
	return _r(b, a + Vector3.UP * 0.05, d, int(largo / 1.05 * 60.0) + 120, ["Rail Balance"], mando, {"lento": true})

## Tobogán (BcnTobogan, el slide del propio atleta dentro del canal): baja esquivando por el carril más despejado y saltando lo bajo.
## Es el piloto de tests/barcelona/atleta.gd (toboganes).
static func _tobogan(b: String, run: BcnRun, k: int) -> Dictionary:
	var tb := run.tobogan
	var t: Dictionary = tb.T[k]
	var v: PackedVector3Array = t.pts
	var d := ObstacleSensor.flat(v[2] - v[1]).normalized()
	var yaw := _yaw(d)
	var mx := {"j": -99}
	var visto := {"~Slide": true, "golpes": 0}
	var mando := func(i: InputIntent, f: int, p: PlayerController) -> void:
		limpia(i)
		p.camera_yaw = yaw
		visto.golpes = tb.golpes
		if tb.en != k: return
		var c := tb.cerca(p.global_position)
		if c.is_empty(): return
		var dd: Vector3 = c[3]; var sd := dd.cross(Vector3.UP); var d3: Vector3 = (v[int(c[1]) + 1] - v[int(c[1])]).normalized(); var w := float(t.w) - 0.45; var best := 0.0; var bl := float(c[2])
		for L: float in [0.0, -0.45, 0.45, -0.85, 0.85]:
			var lib := 0.0; var k0 := int(c[1]); var ant := Vector3.INF
			for kq in range(k0, mini(k0 + 7, v.size() - 1)):
				var dk: Vector3 = ObstacleSensor.flat(v[kq + 1] - v[kq]).normalized(); var sk: Vector3 = dk.cross(Vector3.UP); var q0: Vector3 = v[kq] + sk * (L * w) + (v[kq + 1] - v[kq]) * (float(c[4]) if kq == k0 else 0.5)
				var su := p.sensor.ray(q0 + Vector3.UP * 2.2, q0 + Vector3.DOWN * 2.5); var pk: Vector3 = (su.position if not su.is_empty() else q0) + Vector3.UP * 0.5
				if ant != Vector3.INF:
					var hit := {}
					for an: float in [-0.34, 0.34]:
						var hh := p.sensor.ray(ant + sk * an, pk + sk * an)
						if not hh.is_empty() and (hit.is_empty() or ant.distance_to(hh.position) < ant.distance_to(hit.position)): hit = hh
					if not hit.is_empty(): lib += ant.distance_to(hit.position); break
					lib += ant.distance_to(pk)
				ant = pk
			if lib > best + 0.6: best = lib; bl = L * w
		var x := clampf((bl - float(c[2])) * 1.6, -1.0, 1.0); var vv := sd * x + dd * 0.3
		hacia(i, p, yaw, vv, vv.length())
		var a3 := p.global_position + Vector3.UP * 0.22; var bajo := p.sensor.ray(a3, a3 + d3 * 6.0); var a4 := p.global_position + Vector3.UP * 0.85
		var a5 := p.global_position + Vector3.UP * 0.58; var ancho := true
		if not bajo.is_empty():
			for an: float in [-1.0, 1.0]:
				var hb := p.sensor.ray(a3 + sd * an, a3 + sd * an + d3 * 6.0)
				if hb.is_empty() or absf(a3.distance_to(bajo.position) - (a3 + sd * an).distance_to(hb.position)) > 0.5: ancho = false
		if not bajo.is_empty() and ancho and absf((bajo.normal as Vector3).y) < 0.5 and p.sensor.ray(a5, a5 + d3 * 7.0).is_empty() and p.sensor.ray(a4, a4 + d3 * 7.0).is_empty() and p.state == S.SLIDE and f - int(mx.j) > 45: mx.j = f
		i.jump_pressed = f == int(mx.j); i.jump_held = f >= int(mx.j) and f - int(mx.j) < 9
	print("RecetasBcn tobogán «", t.nombre, "»: sale de ", v[1], " rumbo ", d, ", acaba en ", v[v.size() - 1])
	return _r(b, v[1] + Vector3.UP * 0.25, d, 900, ["~Slide"], mando, {"visto": visto})


## Caída de héroe desde una torre: corre al pretil, lo pasa con VAULT y se deja caer. La caída libre, el mortal de entrada y la recepción
## (rodilla y mano en el suelo) los pone el juego (CaidaLibre). Con `gestos`, ya en caída libre manda un truco (un gesto cada 7 fotogramas,
## agrupado mientras gira): el juego lo da al tocar el suelo, antes del Hero Landing. Al levantarse sale corriendo.
static func _heroe(b: String, pos: Vector3, d: Vector3, gestos: Array, esp: Array) -> Dictionary:
	d = d.normalized()
	var yaw := _yaw(d)
	var e := {"cae": false, "act": -1, "suelo": false}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		e.cae = e.cae or pl.global_position.y < pos.y - 3.5
		if not e.cae:
			i.move = Vector2(0, 1); i.sprint = true
			i.vault_pressed = f % 30 == 20
			return
		if e.act < 0 and pl.caida_l.activa: e.act = f
		if e.act >= 0 and pl.state == S.AIR:
			var k := f - int(e.act) - 4
			if k >= 0 and k % 7 == 0 and k / 7 < gestos.size(): i.flick = gestos[k / 7]
			i.tuck = pl.tricks.active and pl.tricks.has_rotation() and not pl.tricks.all_settled()
		e.suelo = e.suelo or pl.state == S.SKILL
		if e.suelo and pl.state == S.GROUND:
			i.move = Vector2(0, 1); i.sprint = true
	return _r(b, pos, d, 470, esp, mando, {"ajustes": {"trick_controls": 1}})

# ------------------------------------------------------------------ COREOGRAFÍAS
## Azotea → plaza: esprint por la azotea, Reverse Vault sobre el pretil, Triple Full en los 17 m de caída, Safety Roll, sigue esprintando
## y, sin parar, Cork en carrera (SALTO + gesto ↘ a la vez) y sigue.
static func _coreo_azotea() -> Dictionary:
	var r := truco_en("centro", [B, B, B, L, L, L, L], ["Reverse Vault", "Triple Full", "Safety Roll", "Cork"])
	var base: Callable = r.mando
	var e := {"cayo": -1, "j": -1}
	r.mando = func(i: InputIntent, f: int, pl: PlayerController) -> void:
		base.call(i, f, pl)
		if e.cayo < 0 and f > 150 and pl.state == S.ROLL: e.cayo = f
		if e.cayo >= 0 and e.j < 0 and pl.state == S.GROUND and f - int(e.cayo) > 58 and pl.speed() > 5.5:
			e.j = f
			i.jump_pressed = true; i.flick = CK
		if e.j >= 0:
			i.jump_held = f - int(e.j) < 14
			i.tuck = pl.state == S.AIR
	r.frames = 400
	return r

## Muro: carrera por la pared, salto de pared con Double Cork, cae, sigue esprintando y Webster en carrera (SALTO + gesto ↑), y sigue.
static func _coreo_muro(b: String, w: Vector3, n: Vector3, t: Vector3) -> Dictionary:
	var r := _pared(b, w, n, t, "truco", [CK, CK], ["Wall Run", "Wall Jump", "Double Cork", "Webster"])
	var base: Callable = r.mando
	var e := {"cayo": -1, "j": -1}
	r.mando = func(i: InputIntent, f: int, pl: PlayerController) -> void:
		base.call(i, f, pl)
		if e.cayo < 0 and f > 120 and pl.state == S.GROUND: e.cayo = f
		if e.cayo >= 0 and e.j < 0 and pl.state == S.GROUND and f - int(e.cayo) > 30 and pl.speed() > 5.5:
			e.j = f
			i.jump_pressed = true; i.flick = F
		if e.j >= 0:
			i.jump_held = f - int(e.j) < 14
			i.tuck = pl.state == S.AIR
	r.frames = 330
	return r

## Casa Batlló: carrera por la pared, salto de pared hasta la fachada de enfrente, se agarra al canto (Cat Leap), sube, sigue trepando hasta
## la cornisa (4,2 m), se da la vuelta, salta al vacío con un doble mortal atrás, rueda y sale corriendo.
static func _coreo_batllo(b: String) -> Dictionary:
	var w := Vector3(-14.88, 4.34, -293.82)
	var n := Vector3(1, 0, -0.03).normalized()
	var t := Vector3(0.03, 0, 1).normalized()
	var r := _pared(b, w, n, t, "salto")
	var base: Callable = r.mando
	var yaw: float = _yaw(t)
	var e := {"fase": 0, "t": 0, "j": -1, "a": -1}
	var techo := 8.41
	r.mando = func(i: InputIntent, f: int, pl: PlayerController) -> void:
		match int(e.fase):
			0:
				base.call(i, f, pl)
				if pl.state in [S.HANG, S.CLIMB_UP]: e.fase = 1
			1:                                               # trepa: palanca hacia la fachada y SALTO a ritmo
				limpia(i)
				pl.camera_yaw = yaw
				e.t += 1
				i.move = Vector2(0, 1)
				i.jump_pressed = e.t % 26 == 12 or e.t % 26 == 13
				i.jump_held = i.jump_pressed
				if pl.global_position.y > techo - 0.3 and pl.is_on_floor(): e.fase = 2; e.t = 0
			2:                                               # en el balcón: media vuelta y salto a la barandilla
				limpia(i)
				pl.camera_yaw = yaw
				e.t += 1
				hacia(i, pl, yaw, -t); i.sprint = true
				i.jump_pressed = e.t == 15
				i.jump_held = e.t >= 15
				if e.t > 25 and pl.state == S.GROUND and pl.global_position.y > techo + 0.6: e.fase = 3; e.t = 0
			3:                                               # de pie en la barandilla: al vacío con doble mortal atrás
				limpia(i)
				pl.camera_yaw = yaw
				e.t += 1
				hacia(i, pl, yaw, -t); i.sprint = true
				if e.j < 0 and e.t > 6 and pl.state == S.GROUND:
					e.j = f; i.jump_pressed = true
				if e.j >= 0:
					i.jump_held = f - int(e.j) < 14
					if e.a < 0 and pl.state == S.AIR: e.a = f
					if e.a >= 0:
						var k := f - int(e.a) - 1
						if k == 0 or k == 7: i.flick = B
					i.tuck = pl.state == S.AIR
	r.frames = 540
	r.espera = ["Wall Run", "Wall Jump", "Cat Leap", "Climb Up", "Rail Vault", "Double Gainer", "Safety Roll"]
	r.ajustes = {"trick_controls": 1}
	return r

## Barras entre azoteas: salta a la primera, lache de barra en barra y, en la última, se suelta con mortal atrás; cae rodando en la otra azotea.
static func _coreo_barras(b: String, cadenas: Array, cerca: Vector3, salida := [B]) -> Dictionary:
	var z := _mas_cerca(cadenas, cerca)
	var o := Vector3(z[0], z[1], z[2])
	var d := Vector3(z[3], 0, z[4]).normalized()
	var hueco: float = z[5]
	var nb := int(z[8])
	var yaw := _yaw(d)
	var pos := o - d * 0.12 + Vector3.UP * 0.96
	var e := {"fin": false, "n": 0, "u": Vector3.INF, "suelta": -1}
	var mando := func(i: InputIntent, f: int, pl: PlayerController) -> void:
		limpia(i)
		pl.camera_yaw = yaw
		if f < 4: return
		var hg: bool = pl.state == S.HANG and pl.hang.get("bar", false)
		if hg and (e.u as Vector3).distance_to(pl.hang.pivot) > 1.0:
			e.u = pl.hang.pivot; e.n += 1
		e.fin = e.fin or (e.suelta >= 0 and pl.state in [S.GROUND, S.ROLL])
		i.move = Vector2(0, 1)
		if e.fin:
			i.sprint = true
			return
		var listo: bool = hg and pl.state_time > 0.3 and float(pl.hang.phi) > 0.5 and float(pl.hang.omega) > 0.3
		if listo and e.n >= nb and e.suelta < 0:
			e.suelta = f
			i.flick = salida[0]                             # última barra: se suelta con mortal atrás (y lo que siga en `salida`)
		else:
			i.jump_pressed = (pl.state == S.GROUND and f == 10) or listo or (pl.state == S.HANG and not hg and f % 20 == 0)
		var kb := (f - int(e.suelta)) if e.suelta >= 0 else -1
		if kb > 0 and kb % 7 == 0 and kb / 7 < salida.size() and pl.state == S.AIR: i.flick = salida[kb / 7]
		i.jump_held = pl.state == S.AIR
		i.grab_pressed = pl.state == S.AIR and f % 3 == 0 and e.suelta < 0
		i.grab_held = pl.state == S.AIR and e.suelta < 0
		i.tuck = e.suelta >= 0 and pl.state == S.AIR
	return _r(b, pos, d, 460, ["Bar Catch", "Lache"], mando, {"ajustes": {"trick_controls": 1}})
