extends Node
## EL TRÁILER DE PROJECT FREERUN: el plató. Rueda UN plano cada vez, con el juego de verdad y los mismos toques que da un
## jugador en la pantalla (nada se anima a mano), y lo guarda fotograma a fotograma (30 por segundo, 16:9, sin HUD ni
## bandas) junto con los sonidos que le tocan (pasos, saltos, recepciones). El montaje se hace después, fuera.
##   godot --fixed-fps 60 --resolution 1920x1080 res://tests/pelicula_bcn/trailer.tscn -- --plano=<id> --out=<carpeta>
##   --cada=N: ensayo (dibuja uno de cada N) · --lista: escribe los planos que hay
const S := PlayerController.State
## plano → [barrio, función, argumentos]
const PLANOS := {
	"aereo_sagrada": ["sagrada_f", "_aereo", ["Basílica", 1.25, 0.62, 0.20, 2.0, 0.35, 5.0]],
	"aereo_catedral": ["centro", "_aereo", ["Catedral", 1.5, 0.95, 0.42, -1.1, -0.30, 4.5]],
	"aereo_arc": ["arc", "_aereo", ["Arc de Triomf", 2.3, 1.5, 0.75, 0.4, 0.28, 4.0]],
	"aereo_arc_l": ["arc", "_aereo", ["Arc de Triomf", 2.3, 1.5, 0.75, 0.4, 0.28, 4.8]],
	"aereo_batllo": ["eix", "_aereo", ["Casa Batlló", 2.2, 1.3, 0.5, -1.2, 0.5, 5.0]],
	"aereo_palau": ["mj", "_aereo", ["Palau Nacional", 3.0, 2.2, 0.9, -1.75, 0.35, 5.0]],
	"aereo_espanya": ["mj", "_aereo", ["Font de la Plaça", 4.5, 2.6, 1.6, -1.57, 0.6, 5.0]],
	"aereo_venecianes": ["mj", "_aereo", ["Torres Venecianes", 2.4, 1.5, 0.5, -1.2, 0.5, 5.0]],
	"aereo_forum": ["forum", "_aereo", ["Pèrgola", 2.4, 1.6, 0.9, 2.6, 0.30, 4.0]],
	"t_gainer": ["eix", "_truco", ["Casa Batlló", "Gainer", [Vector2(0, -1)], true, "heroica"]],
	"t_webster": ["mj", "_truco", ["Palau Nacional", "Webster", [Vector2(0, 1)], true, "frente"]],
	"t_sideflip": ["arc", "_truco", ["Arc de Triomf", "Sideflip", [Vector2(-1, 0)], true, "vuelta"]],
	"t_cork": ["centro", "_truco", ["Catedral", "Cork", [Vector2(0.7, -0.7)], true, "frente"]],
	"t_cork720": ["sagrada_f", "_truco", ["Basílica", "Cork 720", [Vector2(-0.7, -0.7), Vector2(-1, 0)], true, "lenta"]],
	"t_cheat": ["eix", "_truco", ["Casa Batlló", "Cheat Gainer", [Vector2(0, -1), Vector2(1, 0)], true, "vuelta"]],
	"t_piru": ["mj", "_truco", ["Font de la Plaça", "Piru", [Vector2(0, -1), Vector2.ZERO], true, "heroica"]],
	"t_cadena": ["forum", "_cadena", ["Pèrgola"]],
	# --- SALTOS GRANDES (v4): desde la azotea de 17 m junto a la Catedral. La misma receta se rueda desde varias cámaras
	"g_triple_cork_pla": ["?", "_gran", ["truco_triple_cork",
		[{"t": 0.0, "fija": [27.0, 5.2, -16.7], "mh": 1.0, "zoom": 4.0}, {"t": "c1-0.3", "fija": [27.0, 5.2, -16.7], "mh": 1.0, "zoom": 3.6}, {"t": "c1+0.5", "fija": [27.0, 5.2, -16.7], "mh": 0.9, "zoom": 3.2}, {"t": "fin", "fija": [27.1, 5.2, -16.7], "mh": 1.0, "zoom": 3.0}],
		{"lado": 1.0, "desde": "s1+0.08", "hasta": "c1-0.15", "guarda": false, "lentas": [["s1", 26, 0.22, 150]]}]],
	"g_triple_cork_fre": ["?", "_gran", ["truco_triple_cork",
		[{"t": "s1+0.3", "az": 38.0, "d": 7.0, "h": -2.2, "mh": 0.9, "fov": 46.0, "sy": 1.0}, {"t": "c1-0.25", "az": 24.0, "d": 6.2, "h": -0.6, "mh": 0.9, "fov": 42.0, "sy": 1.0}, {"t": "c1+0.4", "az": 20.0, "d": 4.6, "h": 0.3, "mh": 1.0, "fov": 44.0, "sy": 1.0}, {"t": "fin", "az": 14.0, "d": 4.2, "h": 0.35, "mh": 1.1, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "c1-0.4", "hasta": "c1+1.7", "guarda": false}]],
	"g_triple_cork_det": ["?", "_gran", ["truco_triple_cork",
		[{"t": 1.45, "az": 186.0, "d": 3.0, "h": 1.25, "mh": 1.2, "ad": 1.5, "fov": 52.0, "sy": 1.0}, {"t": "s1-0.1", "az": 176.0, "d": 3.3, "h": 1.5, "mh": 1.1, "ad": 1.0, "fov": 50.0, "sy": 1.0}, {"t": "s1+0.5", "fija": [9.6, -0.7, 2.1], "mh": 0.8, "zoom": 9.0}, {"t": "c1+0.4", "fija": [9.9, -0.7, 2.3], "mh": 0.8, "zoom": 7.0}],
		{"lado": 1.0, "desde": 1.45, "hasta": "s1+0.6"}]],
	"g_triple_full_lat": ["?", "_gran", ["truco_triple_full",
		[{"t": "s1", "az": 112.0, "d": 7.5, "h": 0.6, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "s1+0.8", "az": 96.0, "d": 6.5, "h": -0.3, "mh": 0.9, "fov": 38.0, "sy": 1.0}, {"t": "c1", "az": 70.0, "d": 5.5, "h": 0.4, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "fin", "az": 40.0, "d": 4.6, "h": 0.4, "mh": 1.05, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "s1+0.22", "hasta": "c1+1.2", "guarda": false}]],
	"g_doble_cork_pla": ["?", "_gran", ["truco_doble_cork",
		[{"t": 0.0, "fija": [27.0, 5.2, -16.7], "mh": 1.0, "zoom": 4.0}, {"t": "c1-0.3", "fija": [27.0, 5.2, -16.7], "mh": 1.0, "zoom": 3.6}, {"t": "c1+0.5", "fija": [27.0, 5.2, -16.7], "mh": 0.9, "zoom": 3.2}, {"t": "fin", "fija": [27.1, 5.2, -16.7], "mh": 1.0, "zoom": 3.0}],
		{"lado": 1.0, "desde": "s1+0.08", "hasta": "c1-0.15", "guarda": false}]],
	"g_cork_1440_fre": ["?", "_gran", ["truco_cork_1440",
		[{"t": "s1+0.3", "az": 38.0, "d": 7.0, "h": -2.2, "mh": 0.9, "fov": 46.0, "sy": 1.0}, {"t": "c1-0.25", "az": 24.0, "d": 6.2, "h": -0.6, "mh": 0.9, "fov": 42.0, "sy": 1.0}, {"t": "c1+0.4", "az": 20.0, "d": 4.6, "h": 0.3, "mh": 1.0, "fov": 44.0, "sy": 1.0}, {"t": "fin", "az": 14.0, "d": 4.2, "h": 0.35, "mh": 1.1, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "c1-0.6", "hasta": "fin", "guarda": false}]],
	"g_triple_gainer_lat": ["?", "_gran", ["truco_triple_gainer",
		[{"t": "s1", "az": 112.0, "d": 7.5, "h": 0.6, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "s1+0.8", "az": 96.0, "d": 6.5, "h": -0.3, "mh": 0.9, "fov": 38.0, "sy": 1.0}, {"t": "c1", "az": 70.0, "d": 5.5, "h": 0.4, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "fin", "az": 40.0, "d": 4.6, "h": 0.4, "mh": 1.05, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "s1+0.22", "hasta": "c1+1.2", "guarda": false}]],
	"g_triple_front_pla": ["?", "_gran", ["truco_triple_front",
		[{"t": 0.0, "fija": [27.0, 5.2, -16.7], "mh": 1.0, "zoom": 4.0}, {"t": "c1-0.3", "fija": [27.0, 5.2, -16.7], "mh": 1.0, "zoom": 3.6}, {"t": "c1+0.5", "fija": [27.0, 5.2, -16.7], "mh": 0.9, "zoom": 3.2}, {"t": "fin", "fija": [27.1, 5.2, -16.7], "mh": 1.0, "zoom": 3.0}],
		{"lado": 1.0, "desde": "s1+0.08", "hasta": "c1-0.15", "guarda": false}]],
	"g_double_full_det": ["?", "_gran", ["truco_double_full",
		[{"t": 1.45, "az": 186.0, "d": 3.0, "h": 1.25, "mh": 1.2, "ad": 1.5, "fov": 52.0, "sy": 1.0}, {"t": "s1-0.1", "az": 176.0, "d": 3.3, "h": 1.5, "mh": 1.1, "ad": 1.0, "fov": 50.0, "sy": 1.0}, {"t": "s1+0.5", "fija": [9.6, -0.7, 2.1], "mh": 0.8, "zoom": 9.0}, {"t": "c1+0.4", "fija": [9.9, -0.7, 2.3], "mh": 0.8, "zoom": 7.0}],
		{"lado": 1.0, "desde": 1.45, "hasta": "s1+0.55"}]],
	"g_full_in_lat": ["?", "_gran", ["truco_full_in",
		[{"t": "s1", "az": 112.0, "d": 7.5, "h": 0.6, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "s1+0.8", "az": 96.0, "d": 6.5, "h": -0.3, "mh": 0.9, "fov": 38.0, "sy": 1.0}, {"t": "c1", "az": 70.0, "d": 5.5, "h": 0.4, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "fin", "az": 40.0, "d": 4.6, "h": 0.4, "mh": 1.05, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "s1+0.22", "hasta": "c1+1.2", "guarda": false}]],
	"g_triple_arabian_fre": ["?", "_gran", ["truco_triple_arabian",
		[{"t": "s1+0.3", "az": 38.0, "d": 7.0, "h": -2.2, "mh": 0.9, "fov": 46.0, "sy": 1.0}, {"t": "c1-0.25", "az": 24.0, "d": 6.2, "h": -0.6, "mh": 0.9, "fov": 42.0, "sy": 1.0}, {"t": "c1+0.4", "az": 20.0, "d": 4.6, "h": 0.3, "mh": 1.0, "fov": 44.0, "sy": 1.0}, {"t": "fin", "az": 14.0, "d": 4.2, "h": 0.35, "mh": 1.1, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "c1-0.4", "hasta": "c1+1.7", "guarda": false}]],
	"g_cuadruple_gainer_pla": ["?", "_gran", ["truco_cuadruple_gainer",
		[{"t": 0.0, "fija": [27.0, 5.2, -16.7], "mh": 1.0, "zoom": 4.0}, {"t": "c1-0.3", "fija": [27.0, 5.2, -16.7], "mh": 1.0, "zoom": 3.6}, {"t": "c1+0.5", "fija": [27.0, 5.2, -16.7], "mh": 0.9, "zoom": 3.2}, {"t": "fin", "fija": [27.1, 5.2, -16.7], "mh": 1.0, "zoom": 3.0}],
		{"lado": 1.0, "desde": "s1+0.08", "hasta": "c1-0.15", "guarda": false}]],
	"g_triple_sideflip_lat": ["?", "_gran", ["truco_triple_sideflip",
		[{"t": "s1", "az": 112.0, "d": 7.5, "h": 0.6, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "s1+0.8", "az": 96.0, "d": 6.5, "h": -0.3, "mh": 0.9, "fov": 38.0, "sy": 1.0}, {"t": "c1", "az": 70.0, "d": 5.5, "h": 0.4, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "fin", "az": 40.0, "d": 4.6, "h": 0.4, "mh": 1.05, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "s1+0.22", "hasta": "c1+1.2", "guarda": false}]],
	"g_piru_720_fre": ["?", "_gran", ["truco_piru_720",
		[{"t": "s1+0.3", "az": 38.0, "d": 7.0, "h": -2.2, "mh": 0.9, "fov": 46.0, "sy": 1.0}, {"t": "c1-0.25", "az": 24.0, "d": 6.2, "h": -0.6, "mh": 0.9, "fov": 42.0, "sy": 1.0}, {"t": "c1+0.4", "az": 20.0, "d": 4.6, "h": 0.3, "mh": 1.0, "fov": 44.0, "sy": 1.0}, {"t": "fin", "az": 14.0, "d": 4.2, "h": 0.35, "mh": 1.1, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "c1-0.4", "hasta": "c1+1.7", "guarda": false}]],
	# --- LOS DOS: Sebas va con Máximo (hace lo mismo que él, medio segundo detrás)
	"p_arranque": ["sagrada_f", "_toma", ["Basílica", 46.0,
		[["anda", 70], ["corre", 170]],
		[{"t": 0.3, "az": 14.0, "d": 2.6, "h": 0.16, "mh": 0.5, "la": -0.6, "fov": 44.0}, {"t": 1.3, "az": 22.0, "d": 3.0, "h": 0.2, "mh": 0.8, "la": -0.6, "fov": 44.0},
		 {"t": 2.6, "az": 34.0, "d": 3.8, "h": 0.3, "mh": 1.2, "la": -0.6, "fov": 42.0}, {"t": 4.0, "az": 44.0, "d": 4.4, "h": 0.4, "mh": 1.25, "la": -0.6, "fov": 40.0}],
		{"desde": 0.3, "hasta": 2.3, "sebas": true}]],
	"p_frontal": ["arc", "_toma", ["Arc de Triomf", 44.0,
		[["corre", 240]],
		[{"t": 0.8, "az": 4.0, "d": 7.5, "h": 0.5, "mh": 1.2, "la": -0.6, "fov": 30.0}, {"t": 2.4, "az": 8.0, "d": 5.6, "h": 0.35, "mh": 1.25, "la": -0.6, "fov": 34.0},
		 {"t": 4.0, "az": 16.0, "d": 4.2, "h": 0.25, "mh": 1.3, "la": -0.6, "fov": 40.0}],
		{"desde": 0.8, "hasta": 2.4, "sebas": true}]],
	"gs_duo_pla": ["?", "_gran", ["truco_triple_full@sagrada",
		[{"t": 0.0, "fija": [27.0, 3.0, -10.45], "mh": 1.0, "zoom": 5.2}, {"t": "c1-0.3", "fija": [27.0, 3.0, -10.45], "mh": 1.0, "zoom": 4.6}, {"t": "c1+0.5", "fija": [27.0, 3.0, -10.45], "mh": 0.9, "zoom": 4.0}, {"t": "fin", "fija": [27.1, 3.0, -10.45], "mh": 1.0, "zoom": 3.6}],
		{"lado": 1.0, "desde": "s1+0.15", "hasta": "c1+1.5", "guarda": false, "sebas": true}]],
	"aereo_final": ["sagrada_f", "_aereo", ["Basílica", 0.75, 1.5, 0.22, 2.0, 0.45, 8.0, 6.4]],
	"aereo_catedral_c": ["centro", "_aereo", ["Catedral", 1.5, 0.95, 0.42, -1.1, -0.30, 5.2, 3.75]],
	# --- los mismos saltos en la SAGRADA FAMÍLIA: desde la plaza, mirando atrás y arriba, la Basílica queda detrás del atleta
	"gs_triple_cork_pla": ["?", "_gran", ["truco_triple_cork@sagrada",
		[{"t": 0.0, "fija": [26.5, 2.5, -10.45], "mh": 1.0, "zoom": 4.0}, {"t": "c1-0.3", "fija": [26.5, 2.5, -10.45], "mh": 1.0, "zoom": 3.6}, {"t": "c1+0.5", "fija": [26.5, 2.5, -10.45], "mh": 0.9, "zoom": 3.2}, {"t": "fin", "fija": [26.6, 2.5, -10.45], "mh": 1.0, "zoom": 3.0}],
		{"lado": 1.0, "desde": "s1+0.15", "hasta": "c1+1.3", "guarda": false, "lentas": [["s1", 26, 0.22, 150]]}]],
	"gs_cork_1440_pla": ["?", "_gran", ["truco_cork_1440@sagrada",
		[{"t": 0.0, "fija": [27.5, 3.5, -10.45], "mh": 1.0, "zoom": 4.4}, {"t": "c1-0.3", "fija": [27.5, 3.5, -10.45], "mh": 1.0, "zoom": 4.0}, {"t": "c1+0.5", "fija": [27.5, 3.5, -10.45], "mh": 0.9, "zoom": 3.2}, {"t": "fin", "fija": [27.6, 3.5, -10.45], "mh": 1.0, "zoom": 3.0}],
		{"lado": -1.0, "desde": "s1+0.15", "hasta": "c1+1.3", "guarda": false}]],
	"gs_doble_cork_sal": ["?", "_gran", ["truco_doble_cork@sagrada",
		[{"t": "c1-0.5", "az": 30.0, "d": 6.4, "h": -0.6, "mh": 0.9, "fov": 42.0, "sy": 1.0}, {"t": "c1+0.4", "az": 20.0, "d": 4.6, "h": 0.3, "mh": 1.0, "fov": 44.0, "sy": 1.0}, {"t": "fin", "az": 14.0, "d": 4.2, "h": 0.35, "mh": 1.1, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "c1-0.35", "hasta": "c1+1.7", "guarda": false}]],
	"gs2_cuadruple_gainer_lat": ["?", "_gran", ["truco_cuadruple_gainer@sagrada2",
		[{"t": "s1", "az": 112.0, "d": 7.5, "h": 0.6, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "s1+0.8", "az": 96.0, "d": 6.5, "h": -0.3, "mh": 0.9, "fov": 38.0, "sy": 1.0}, {"t": "c1", "az": 70.0, "d": 5.5, "h": 0.4, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "fin", "az": 40.0, "d": 4.6, "h": 0.4, "mh": 1.05, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "s1+0.95", "hasta": "c1+1.2", "guarda": false}]],
	"gs2_triple_full_pla": ["?", "_gran", ["truco_triple_full@sagrada2",
		[{"t": 0.0, "fija": [29.5, 5.0, -17.85], "mh": 1.0, "zoom": 4.0}, {"t": "c1-0.3", "fija": [29.5, 5.0, -17.85], "mh": 1.0, "zoom": 3.6}, {"t": "c1+0.5", "fija": [29.5, 5.0, -17.85], "mh": 0.9, "zoom": 3.2}, {"t": "fin", "fija": [29.6, 5.0, -17.85], "mh": 1.0, "zoom": 3.0}],
		{"lado": 1.0, "desde": "s1+0.15", "hasta": "c1+1.3", "guarda": false}]],
	# --- más sitios: Arc de Triomf (20 m), Passeig de Gràcia junto a Casa Batlló (25 m) y de azotea a azotea
	"ga_cuadruple_gainer_pla": ["?", "_gran", ["truco_cuadruple_gainer@arc",
		[{"t": 0.0, "fija": [27.5, 3.5, -19.8], "mh": 1.0, "zoom": 4.0}, {"t": "c1-0.3", "fija": [27.5, 3.5, -19.8], "mh": 1.0, "zoom": 3.6}, {"t": "c1+0.5", "fija": [27.5, 3.5, -19.8], "mh": 0.9, "zoom": 3.2}, {"t": "fin", "fija": [27.6, 3.5, -19.8], "mh": 1.0, "zoom": 3.0}],
		{"lado": 1.0, "desde": "s1+0.15", "hasta": "c1+1.3", "guarda": false}]],
	"ga_triple_full_lat": ["?", "_gran", ["truco_triple_full@arc",
		[{"t": "s1", "az": 112.0, "d": 7.5, "h": 0.6, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "s1+0.8", "az": 96.0, "d": 6.5, "h": -0.3, "mh": 0.9, "fov": 38.0, "sy": 1.0}, {"t": "c1", "az": 70.0, "d": 5.5, "h": 0.4, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "fin", "az": 40.0, "d": 4.6, "h": 0.4, "mh": 1.05, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "s1+0.15", "hasta": "c1+1.2", "guarda": false}]],
	"ge_triple_cork_det": ["?", "_gran", ["truco_triple_cork@eix",
		[{"t": 0.6, "az": 186.0, "d": 3.0, "h": 1.25, "mh": 1.2, "ad": 1.5, "fov": 52.0, "sy": 1.0}, {"t": "s1-0.1", "az": 176.0, "d": 3.3, "h": 1.5, "mh": 1.1, "ad": 1.0, "fov": 50.0, "sy": 1.0}, {"t": "s1+0.5", "fija": [7.4, -0.7, 2.1], "mh": 0.8, "zoom": 9.0}, {"t": "c1+0.4", "fija": [7.7, -0.7, 2.3], "mh": 0.8, "zoom": 7.0}],
		{"lado": 1.0, "desde": 0.6, "hasta": "s1+0.75"}]],
	"ge_cork_1440_lat": ["?", "_gran", ["truco_cork_1440@eix",
		[{"t": "s1", "az": 112.0, "d": 7.5, "h": 0.6, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "s1+0.8", "az": 96.0, "d": 6.5, "h": -0.3, "mh": 0.9, "fov": 38.0, "sy": 1.0}, {"t": "c1", "az": 70.0, "d": 5.5, "h": 0.4, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "fin", "az": 40.0, "d": 4.6, "h": 0.4, "mh": 1.05, "fov": 42.0, "sy": 1.0}],
		{"lado": -1.0, "desde": "s1+0.4", "hasta": "c1+1.2", "guarda": false}]],
	"gz_triple_cork_lat": ["?", "_gran", ["truco_triple_cork@azoteas_centro",
		[{"t": "s1-0.5", "az": 112.0, "d": 7.5, "h": 0.6, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "s1+0.8", "az": 96.0, "d": 6.5, "h": -0.3, "mh": 0.9, "fov": 38.0, "sy": 1.0}, {"t": "c1", "az": 70.0, "d": 5.5, "h": 0.4, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "fin", "az": 40.0, "d": 4.6, "h": 0.4, "mh": 1.05, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "s1-0.5", "hasta": "c1+1.2", "guarda": false}]],
	"gz_doble_cork_lat2": ["?", "_gran", ["truco_doble_cork@azoteas_centro",
		[{"t": "s1-0.5", "az": 112.0, "d": 7.5, "h": 0.6, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "s1+0.8", "az": 96.0, "d": 6.5, "h": -0.3, "mh": 0.9, "fov": 38.0, "sy": 1.0}, {"t": "c1", "az": 70.0, "d": 5.5, "h": 0.4, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "fin", "az": 40.0, "d": 4.6, "h": 0.4, "mh": 1.05, "fov": 42.0, "sy": 1.0}],
		{"lado": -1.0, "desde": "s1-0.5", "hasta": "c1+1.2", "guarda": false}]],
	"gzs_triple_full_lat": ["?", "_gran", ["truco_triple_full@azoteas_sagrada",
		[{"t": "s1-0.5", "az": 112.0, "d": 7.5, "h": 0.6, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "s1+0.8", "az": 96.0, "d": 6.5, "h": -0.3, "mh": 0.9, "fov": 38.0, "sy": 1.0}, {"t": "c1", "az": 70.0, "d": 5.5, "h": 0.4, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "fin", "az": 40.0, "d": 4.6, "h": 0.4, "mh": 1.05, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "s1+0.3", "hasta": "c1-0.1", "guarda": false}]],
	# --- LO MÁS DIFÍCIL (v4, segunda tanda): la torre de la Catedral (54 m), muro + doble cork, barras y la coreografía de Batlló
	"h_torre_arriba": ["?", "_gran", ["heroe_triple_full",
		[{"t": 0.15, "az": 190.0, "d": 3.4, "h": 1.5, "mh": 1.2, "ad": 1.5, "fov": 54.0, "sy": 1.0}, {"t": "s1", "az": 176.0, "d": 3.6, "h": 1.9, "mh": 1.0, "ad": 1.0, "fov": 54.0, "sy": 1.0},
		 {"t": "s1+0.7", "fija": [3.0, -0.9, 2.4], "mh": 0.8, "zoom": 9.0}, {"t": "s1+2.2", "fija": [3.4, -0.9, 2.6], "mh": 0.8, "zoom": 7.0}],
		{"lado": 1.0, "desde": 0.15, "hasta": "s1+0.55", "limpia": true, "lentas": [["s1", -4, 0.35, 36]], "vuelo": [58, [Vector2(0, -1), Vector2(0, -1), Vector2(0, -1), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0)]]}]],
	"h_torre_arriba_b": ["?", "_gran", ["heroe_triple_full",
		[{"t": 0.15, "az": 190.0, "d": 3.4, "h": 1.5, "mh": 1.2, "ad": 1.5, "fov": 54.0, "sy": 1.0}, {"t": "s1", "az": 176.0, "d": 3.6, "h": 1.9, "mh": 1.0, "ad": 1.0, "fov": 54.0, "sy": 1.0},
		 {"t": "s1+0.9", "az": 178.0, "d": 3.0, "h": 2.1, "mh": 0.8, "ad": 1.0, "fov": 54.0, "sy": 0.0}, {"t": "s1+2.2", "az": 180.0, "d": 2.6, "h": 2.3, "mh": 0.6, "ad": 1.0, "fov": 54.0, "sy": 0.0}],
		{"lado": 1.0, "desde": 0.15, "hasta": "s1+0.62", "limpia": true, "lentas": [["s1", -4, 0.35, 36]], "vuelo": [58, [Vector2(0, -1), Vector2(0, -1), Vector2(0, -1), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0)]]}]],
	"h_torre_cae": ["?", "_gran", ["heroe_triple_full",
		[{"t": "s1", "az": 104.0, "d": 6.0, "h": 0.4, "mh": 0.6, "fov": 42.0, "sy": 1.0}, {"t": "s1+1.2", "az": 90.0, "d": 4.4, "h": -0.6, "mh": 0.5, "fov": 40.0, "sy": 1.0},
		 {"t": "c1-0.2", "az": 60.0, "d": 7.0, "h": -0.5, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "c1+0.6", "az": 50.0, "d": 5.5, "h": 0.4, "mh": 0.8, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "s1+0.6", "hasta": "s1+2.05", "guarda": false, "limpia": true, "vuelo": [58, [Vector2(0, -1), Vector2(0, -1), Vector2(0, -1), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0)]]}]],
	"h_torre_suelo": ["?", "_gran", ["heroe_triple_full",
		[{"t": 0.0, "fija": [11.6, 2.8, -54.0], "mh": 0.8, "zoom": 3.8}, {"t": "c1-0.2", "fija": [11.6, 2.8, -54.0], "mh": 0.9, "zoom": 3.6}, {"t": "c1+0.8", "fija": [11.6, 2.8, -54.0], "mh": 0.8, "zoom": 3.0},
		 {"t": "fin", "fija": [11.7, 2.8, -54.0], "mh": 1.0, "zoom": 3.2}],
		{"lado": 1.0, "desde": "c1-1.8", "hasta": "c1+2.5", "guarda": false, "limpia": true, "lentas": [["s1", 82, 0.4, 34]], "vuelo": [58, [Vector2(0, -1), Vector2(0, -1), Vector2(0, -1), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0)]]}]],
	"m_muro": ["?", "_gran", ["coreo_muro_catedral",
		[{"t": 0.9, "az": 150.0, "d": 4.0, "h": 0.5, "mh": 1.2, "ad": 1.5, "fov": 48.0, "sy": 0.6}, {"t": "s1", "az": 110.0, "d": 4.6, "h": 0.4, "mh": 1.4, "fov": 46.0, "sy": 0.6},
		 {"t": "s1+0.9", "az": 80.0, "d": 4.8, "h": 0.3, "mh": 1.5, "fov": 46.0, "sy": 0.6}, {"t": "c1+0.3", "az": 55.0, "d": 4.4, "h": 0.4, "mh": 1.2, "fov": 44.0, "sy": 0.6},
		 {"t": "fin", "az": 28.0, "d": 4.6, "h": 0.3, "mh": 1.25, "fov": 44.0, "sy": 0.6}],
		{"lado": -1.0, "desde": 1.3, "hasta": "fin", "limpia": true}]],
	"m_muro_f": ["?", "_gran", ["coreo_muro_catedral",
		[{"t": 1.0, "az": 16.0, "d": 6.2, "h": 0.3, "mh": 1.3, "fov": 44.0, "sy": 0.5}, {"t": "s1", "az": 10.0, "d": 5.6, "h": 0.3, "mh": 1.6, "fov": 44.0, "sy": 0.5},
		 {"t": "c2+0.2", "az": 4.0, "d": 5.0, "h": 0.35, "mh": 1.2, "fov": 44.0, "sy": 0.5}, {"t": "fin", "az": 2.0, "d": 4.4, "h": 0.3, "mh": 1.25, "fov": 42.0, "sy": 0.5}],
		{"lado": -1.0, "desde": 1.0, "hasta": "fin", "limpia": true}]],
	"b_barras": ["?", "_gran", ["coreo_barras",
		[{"t": 0.1, "az": 120.0, "d": 6.5, "h": 1.0, "mh": 1.0, "fov": 44.0, "sy": 1.0}, {"t": 2.0, "az": 95.0, "d": 6.0, "h": 0.2, "mh": 1.0, "fov": 42.0, "sy": 1.0},
		 {"t": 4.0, "az": 70.0, "d": 6.0, "h": -0.4, "mh": 1.0, "fov": 42.0, "sy": 1.0}, {"t": 5.4, "az": 50.0, "d": 5.5, "h": 0.3, "mh": 1.0, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": 1.5, "hasta": 5.3, "guarda": false, "limpia": true, "mobiliario": true}]],
	"k_batllo": ["?", "_gran", ["coreo_batllo",
		[{"t": 1.0, "az": 160.0, "d": 3.8, "h": 0.6, "mh": 1.3, "ad": 1.5, "fov": 50.0, "sy": 0.8}, {"t": 1.9, "az": 125.0, "d": 4.2, "h": 0.4, "mh": 1.5, "fov": 48.0, "sy": 0.8},
		 {"t": 3.2, "az": 100.0, "d": 4.6, "h": 0.0, "mh": 1.2, "fov": 46.0, "sy": 0.8}, {"t": 5.6, "az": 110.0, "d": 4.6, "h": 0.6, "mh": 1.2, "fov": 46.0, "sy": 0.9},
		 {"t": 7.4, "az": 80.0, "d": 5.0, "h": -0.6, "mh": 1.0, "fov": 44.0, "sy": 0.9}, {"t": "fin", "az": 40.0, "d": 4.6, "h": 0.4, "mh": 1.1, "fov": 44.0, "sy": 1.0}],
		{"lado": -1.0, "desde": 1.0, "hasta": "fin", "guarda": false, "limpia": true}]],
	# --- RONDA 2: los saltos grandes en la caída libre del juego (en picado → truco → aterrizaje de héroe), sin tramo cayendo de pie
	"r_sag_pla": ["?", "_gran", ["truco_triple_cork@sagrada",
		[{"t": 0.0, "fija": [26.5, 2.5, -10.45], "mh": 1.0, "zoom": 3.4}, {"t": "c1-0.3", "fija": [26.5, 2.5, -10.45], "mh": 1.0, "zoom": 3.1999999999999997}, {"t": "fin", "fija": [26.5, 2.5, -10.45], "mh": 0.8, "zoom": 3.0}],
		{"lado": 1.0, "desde": "s1+0.1", "hasta": "c1+1.0", "guarda": false, "limpia": true, "pecho": 4}]],
	"r_sag2_pla": ["?", "_gran", ["truco_triple_full@sagrada2",
		[{"t": 0.0, "fija": [29.5, 5.0, -17.85], "mh": 1.0, "zoom": 3.4}, {"t": "c1-0.3", "fija": [29.5, 5.0, -17.85], "mh": 1.0, "zoom": 3.1999999999999997}, {"t": "fin", "fija": [29.5, 5.0, -17.85], "mh": 0.8, "zoom": 3.0}],
		{"lado": 1.0, "desde": "s1+0.1", "hasta": "c1+1.0", "guarda": false, "limpia": true, "pecho": 4}]],
	"r_sag2_lat": ["?", "_gran", ["truco_cuadruple_gainer@sagrada2",
		[{"t": "s1", "az": 112.0, "d": 7.0, "h": 0.6, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "s1+0.8", "az": 96.0, "d": 6.0, "h": -0.3, "mh": 0.9, "fov": 38.0, "sy": 1.0}, {"t": "c1", "az": 70.0, "d": 5.2, "h": 0.4, "mh": 0.8, "fov": 40.0, "sy": 1.0}, {"t": "fin", "az": 50.0, "d": 4.6, "h": 0.4, "mh": 0.8, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "s1+0.6", "hasta": "c1+1.0", "guarda": false, "limpia": true, "pecho": 4}]],
	"r_cen_pla": ["?", "_gran", ["truco_triple_cork",
		[{"t": 0.0, "fija": [27.0, 5.2, -16.7], "mh": 1.0, "zoom": 3.4}, {"t": "c1-0.3", "fija": [27.0, 5.2, -16.7], "mh": 1.0, "zoom": 3.1999999999999997}, {"t": "fin", "fija": [27.0, 5.2, -16.7], "mh": 0.8, "zoom": 3.0}],
		{"lado": 1.0, "desde": "s1+0.1", "hasta": "c1-0.1", "guarda": false, "limpia": true, "pecho": 4}]],
	"r_cen_sal": ["?", "_gran", ["truco_triple_full",
		[{"t": "c1-0.6", "az": 30.0, "d": 6.4, "h": -0.6, "mh": 0.9, "fov": 42.0, "sy": 1.0}, {"t": "c1+0.3", "az": 20.0, "d": 4.8, "h": 0.3, "mh": 0.8, "fov": 44.0, "sy": 1.0}, {"t": "fin", "az": 14.0, "d": 4.4, "h": 0.35, "mh": 0.9, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "c1-0.6", "hasta": "c1+1.1", "guarda": false, "limpia": true, "pecho": 4}]],
	"r_eix_lat": ["?", "_gran", ["truco_cork_1440@eix",
		[{"t": "s1", "az": 112.0, "d": 7.0, "h": 0.6, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "s1+0.8", "az": 96.0, "d": 6.0, "h": -0.3, "mh": 0.9, "fov": 38.0, "sy": 1.0}, {"t": "c1", "az": 70.0, "d": 5.2, "h": 0.4, "mh": 0.8, "fov": 40.0, "sy": 1.0}, {"t": "fin", "az": 50.0, "d": 4.6, "h": 0.4, "mh": 0.8, "fov": 42.0, "sy": 1.0}],
		{"lado": -1.0, "desde": "s1+0.45", "hasta": "c1+1.0", "guarda": false, "limpia": true, "pecho": 4}]],
	"r_duo_pla": ["?", "_gran", ["truco_triple_full@sagrada",
		[{"t": 0.0, "fija": [27.0, 3.0, -10.45], "mh": 1.0, "zoom": 4.2}, {"t": "c1-0.3", "fija": [27.0, 3.0, -10.45], "mh": 1.0, "zoom": 4.0}, {"t": "fin", "fija": [27.0, 3.0, -10.45], "mh": 0.8, "zoom": 3.0}],
		{"lado": 1.0, "desde": "s1+0.1", "hasta": "c1+1.0", "guarda": false, "limpia": true, "pecho": 4, "sebas": true}]],
	"r_eix_det": ["?", "_gran", ["truco_triple_cork@eix",
		[{"t": 0.6, "az": 186.0, "d": 3.0, "h": 1.25, "mh": 1.2, "ad": 1.5, "fov": 52.0, "sy": 1.0}, {"t": "s1-0.1", "az": 178.0, "d": 3.3, "h": 1.5, "mh": 1.1, "ad": 1.0, "fov": 52.0, "sy": 1.0},
		 {"t": "s1+0.9", "az": 180.0, "d": 2.6, "h": 2.3, "mh": 0.5, "ad": 0.5, "fov": 56.0, "sy": 0.0}, {"t": "s1+1.6", "az": 180.0, "d": 2.4, "h": 2.4, "mh": 0.4, "ad": 0.3, "fov": 56.0, "sy": 0.0}],
		{"lado": 1.0, "desde": 0.6, "hasta": "s1+1.3", "limpia": true, "pecho": 4}]],
	"r_torre_arriba": ["?", "_gran", ["heroe_triple_full",
		[{"t": 0.15, "az": 190.0, "d": 3.4, "h": 1.5, "mh": 1.2, "ad": 1.5, "fov": 54.0, "sy": 1.0}, {"t": "s1", "az": 176.0, "d": 3.6, "h": 1.9, "mh": 1.0, "ad": 1.0, "fov": 54.0, "sy": 1.0},
		 {"t": "s1+0.8", "az": 178.0, "d": 3.0, "h": 2.3, "mh": 0.5, "ad": 0.6, "fov": 56.0, "sy": 0.0}, {"t": "s1+2.0", "az": 180.0, "d": 2.6, "h": 2.5, "mh": 0.3, "ad": 0.3, "fov": 56.0, "sy": 0.0}],
		{"lado": 1.0, "desde": 0.15, "hasta": "s1+1.1", "limpia": true, "vuelo": [58, [Vector2(0, -1), Vector2(0, -1), Vector2(0, -1), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0)]]}]],
	"r_torre_suelo": ["?", "_gran", ["heroe_triple_full",
		[{"t": 0.0, "fija": [12.5, 2.8, -54.0], "mh": 0.8, "zoom": 3.8}, {"t": "c1-0.2", "fija": [12.5, 2.8, -54.0], "mh": 0.9, "zoom": 3.6}, {"t": "c1+0.8", "fija": [12.5, 2.8, -54.0], "mh": 0.8, "zoom": 3.0},
		 {"t": "fin", "fija": [12.6, 2.8, -54.0], "mh": 1.0, "zoom": 3.2}],
		{"lado": 1.0, "desde": "c1-1.6", "hasta": "c1+1.5", "sol": [0.62, 0.5, 0.42], "guarda": false, "limpia": true, "lentas": [["s1", 82, 0.4, 34]], "vuelo": [58, [Vector2(0, -1), Vector2(0, -1), Vector2(0, -1), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0)]]}]],
	"c_batllo2": ["eix", "_toma", ["Casa Batlló", 44.0,
		[["veloz", 6.4], ["gesto", [Vector2(0, -1)]], ["corre", 26], ["gesto", [Vector2(0.7, -0.7)]], ["corre", 22], ["gesto", [Vector2(0, 1)]], ["corre", 62]],
		[{"t": "s1-1.2", "az": 28.0, "d": 3.4, "h": 0.22, "mh": 1.2, "fov": 50.0}, {"t": "s1", "az": 60.0, "d": 3.2, "h": 0.3, "mh": 1.3, "fov": 46.0},
		 {"t": "c1+0.2", "az": 96.0, "d": 3.6, "h": 0.7, "mh": 1.15, "fov": 42.0}, {"t": "s2+0.25", "az": 130.0, "d": 3.3, "h": 0.5, "mh": 1.3, "fov": 44.0},
		 {"t": "c2+0.3", "az": 100.0, "d": 4.2, "h": 0.9, "mh": 1.2, "fov": 40.0}, {"t": "s3+0.2", "az": 62.0, "d": 3.4, "h": 0.3, "mh": 1.35, "fov": 46.0},
		 {"t": "fin", "az": 30.0, "d": 4.6, "h": 0.5, "mh": 1.2, "fov": 44.0}],
		{"desde": "s1-1.2", "hasta": "c2+0.45", "lentas": [["s2", 14, 0.35, 34]], "limpia": true, "espera": ["Gainer", "Cork", "Webster"]}]],
	"p_arranque2": ["sagrada_f", "_toma", ["Basílica", 46.0,
		[["corre", 230]],
		[{"t": 0.9, "az": 16.0, "d": 4.8, "h": 0.25, "mh": 1.05, "la": -0.6, "fov": 46.0}, {"t": 2.0, "az": 26.0, "d": 4.4, "h": 0.3, "mh": 1.1, "la": -0.6, "fov": 46.0},
		 {"t": 3.1, "az": 36.0, "d": 4.4, "h": 0.35, "mh": 1.15, "la": -0.6, "fov": 44.0}],
		{"desde": 0.9, "hasta": 3.0, "sebas": true, "limpia": true}]],
	"r_cen_lat": ["?", "_gran", ["truco_triple_gainer",
		[{"t": "s1", "az": 112.0, "d": 7.0, "h": 0.6, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "s1+0.8", "az": 96.0, "d": 6.0, "h": -0.3, "mh": 0.9, "fov": 38.0, "sy": 1.0}, {"t": "c1", "az": 70.0, "d": 5.2, "h": 0.4, "mh": 0.8, "fov": 40.0, "sy": 1.0}, {"t": "fin", "az": 50.0, "d": 4.6, "h": 0.4, "mh": 0.8, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "s1+0.3", "hasta": "c1+1.0", "guarda": false, "limpia": true, "pecho": 4}]],
	"r_sag_sal": ["?", "_gran", ["truco_doble_cork@sagrada",
		[{"t": "c1-0.6", "az": 30.0, "d": 6.4, "h": -0.6, "mh": 0.9, "fov": 42.0, "sy": 1.0}, {"t": "c1+0.3", "az": 20.0, "d": 4.8, "h": 0.3, "mh": 0.8, "fov": 44.0, "sy": 1.0}, {"t": "fin", "az": 14.0, "d": 4.4, "h": 0.35, "mh": 0.9, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "c1-0.6", "hasta": "c1+1.2", "guarda": false, "limpia": true, "pecho": 4}]],
	"r_sag2_sal": ["?", "_gran", ["truco_triple_cork@sagrada2",
		[{"t": "c1-0.6", "az": 30.0, "d": 6.4, "h": -0.6, "mh": 0.9, "fov": 42.0, "sy": 1.0}, {"t": "c1+0.3", "az": 20.0, "d": 4.8, "h": 0.3, "mh": 0.8, "fov": 44.0, "sy": 1.0}, {"t": "fin", "az": 14.0, "d": 4.4, "h": 0.35, "mh": 0.9, "fov": 42.0, "sy": 1.0}],
		{"lado": -1.0, "desde": "c1-0.6", "hasta": "c1+1.2", "guarda": false, "limpia": true, "pecho": 4}]],
	"h_torre_cae2": ["?", "_gran", ["heroe_triple_full",
		[{"t": "s1", "az": 104.0, "d": 6.0, "h": 0.4, "mh": 0.6, "fov": 42.0, "sy": 1.0}, {"t": "s1+1.2", "az": 90.0, "d": 4.4, "h": -0.6, "mh": 0.5, "fov": 40.0, "sy": 1.0},
		 {"t": "c1-0.2", "az": 60.0, "d": 7.0, "h": -0.5, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "c1+0.6", "az": 50.0, "d": 5.5, "h": 0.4, "mh": 0.8, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "s1+0.6", "hasta": "s1+2.2", "guarda": false, "limpia": true, "vuelo": [66, [Vector2(0, -1), Vector2(0, -1), Vector2(0, -1), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0)]]}]],
	"p_arranque3": ["sagrada_f", "_toma", ["Basílica", 46.0,
		[["corre", 240]],
		[{"t": 0.2, "az": 8.0, "d": 5.6, "h": 0.3, "mh": 1.15, "la": -0.6, "fov": 40.0}, {"t": 1.6, "az": 14.0, "d": 4.8, "h": 0.3, "mh": 1.25, "la": -0.6, "fov": 42.0},
		 {"t": 3.0, "az": 22.0, "d": 4.2, "h": 0.35, "mh": 1.3, "la": -0.6, "fov": 44.0}],
		{"desde": 0.25, "hasta": 2.95, "sebas": true, "limpia": true}]],
	"v_kong": ["?", "_gran", ["kong_banco_gracia",
		[{"t": 0.6, "az": 30.0, "d": 4.4, "h": 0.25, "mh": 1.1, "fov": 46.0}, {"t": 1.2, "az": 62.0, "d": 3.4, "h": 0.3, "mh": 1.2, "fov": 46.0}, {"t": 2.2, "az": 100.0, "d": 3.8, "h": 0.5, "mh": 1.15, "fov": 44.0}],
		{"lado": 1.0, "desde": 0.65, "hasta": 2.15, "limpia": true}]],
	"v_coche": ["?", "_gran", ["kongup_coche",
		[{"t": 0.6, "az": 24.0, "d": 5.4, "h": 0.3, "mh": 1.2, "fov": 46.0, "sy": 0.6}, {"t": 1.4, "az": 40.0, "d": 4.6, "h": 0.4, "mh": 1.3, "fov": 46.0, "sy": 0.6}, {"t": 2.8, "az": 74.0, "d": 4.4, "h": 0.5, "mh": 1.2, "fov": 44.0, "sy": 0.6}],
		{"lado": -1.0, "desde": 0.65, "hasta": 2.75, "limpia": true}]],
	"k_azo": ["?", "_gran", ["coreo_azotea_plaza",
		[{"t": "c1-0.1", "az": 18.0, "d": 4.8, "h": 0.3, "mh": 0.9, "fov": 44.0}, {"t": "s2-0.2", "az": 30.0, "d": 4.6, "h": 0.3, "mh": 1.2, "fov": 44.0},
		 {"t": "s2+0.4", "az": 58.0, "d": 3.8, "h": 0.3, "mh": 1.35, "fov": 46.0}, {"t": "fin", "az": 84.0, "d": 4.2, "h": 0.5, "mh": 1.15, "fov": 44.0}],
		{"lado": 1.0, "desde": "c1", "hasta": "c2+0.6", "guarda": false, "limpia": true, "lentas": [["s2", 14, 0.35, 34]]}]],
	"x_pecho": ["?", "_gran", ["truco_triple_cork@sagrada",
		[{"t": 0.0, "fija": [26.5, 2.5, -10.45], "mh": 1.0, "zoom": 3.4}, {"t": "c1-0.3", "fija": [26.5, 2.5, -10.45], "mh": 1.0, "zoom": 3.2}, {"t": "fin", "fija": [26.5, 2.5, -10.45], "mh": 0.8, "zoom": 3.0}],
		{"lado": 1.0, "desde": "s1+0.1", "hasta": "c1+1.0", "guarda": false, "limpia": true, "pecho": 4}]],
	# cenital: desde muy arriba, a plomo sobre la plaza
	"g_triple_gainer_cen": ["?", "_gran", ["truco_triple_gainer",
		[{"t": 0.0, "fija": [15.0, 1.5, 10.0], "mh": 0.9, "zoom": 9.0}, {"t": "c1", "fija": [17.0, 1.5, 9.0], "mh": 0.9, "zoom": 7.0}, {"t": "fin", "fija": [18.0, 1.5, 8.5], "mh": 0.9, "zoom": 6.5}],
		{"lado": 1.0, "desde": "s1+0.1", "hasta": "c1+0.9", "guarda": false}]],
	# persecución: detrás y encima, se tira con él
	"g_doble_cork_seg": ["?", "_gran", ["truco_doble_cork",
		[{"t": 1.45, "az": 184.0, "d": 3.2, "h": 1.5, "mh": 1.1, "ad": 1.5, "fov": 56.0, "sy": 1.0}, {"t": "s1+0.3", "az": 180.0, "d": 3.6, "h": 2.6, "mh": 0.9, "ad": 1.0, "fov": 60.0, "sy": 1.0},
		 {"t": "c1-0.2", "az": 176.0, "d": 4.2, "h": 3.4, "mh": 0.9, "ad": 0.6, "fov": 58.0, "sy": 1.0}, {"t": "fin", "az": 168.0, "d": 4.0, "h": 1.6, "mh": 1.0, "ad": 1.5, "fov": 52.0, "sy": 1.0}],
		{"lado": 1.0, "desde": 1.45, "hasta": "c1+1.0", "guarda": false}]],
	# --- TOMAS CONTINUAS (v4): varios trucos seguidos sin dejar de correr, la cámara cambia de sitio sin cortar
	"c_batllo": ["eix", "_toma", ["Casa Batlló", 44.0,
		[["veloz", 6.4], ["gesto", [Vector2(0, -1)]], ["corre", 26], ["gesto", [Vector2(0.7, -0.7)]], ["corre", 22], ["gesto", [Vector2(0, 1)]], ["corre", 62]],
		[{"t": "s1-1.2", "az": 28.0, "d": 3.4, "h": 0.22, "mh": 1.2, "fov": 50.0}, {"t": "s1", "az": 60.0, "d": 3.2, "h": 0.3, "mh": 1.3, "fov": 46.0},
		 {"t": "c1+0.2", "az": 96.0, "d": 3.6, "h": 0.7, "mh": 1.15, "fov": 42.0}, {"t": "s2+0.25", "az": 130.0, "d": 3.3, "h": 0.5, "mh": 1.3, "fov": 44.0},
		 {"t": "c2+0.3", "az": 100.0, "d": 4.2, "h": 0.9, "mh": 1.2, "fov": 40.0}, {"t": "s3+0.2", "az": 62.0, "d": 3.4, "h": 0.3, "mh": 1.35, "fov": 46.0},
		 {"t": "fin", "az": 30.0, "d": 4.6, "h": 0.5, "mh": 1.2, "fov": 44.0}],
		{"desde": "s1-1.2", "hasta": "fin", "lentas": [["s2", 14, 0.35, 34]], "espera": ["Gainer", "Cork", "Webster"]}]],
	"c_batllo_b": ["eix", "_toma", ["Casa Batlló", 44.0,
		[["veloz", 6.4], ["gesto", [Vector2(0, -1)]], ["corre", 26], ["gesto", [Vector2(0.7, -0.7)]], ["corre", 22], ["gesto", [Vector2(0, 1)]], ["corre", 62]],
		[{"t": "s1-1.2", "az": 28.0, "d": 3.4, "h": 0.22, "mh": 1.2, "fov": 50.0}, {"t": "s1", "az": 60.0, "d": 3.2, "h": 0.3, "mh": 1.3, "fov": 46.0},
		 {"t": "c1+0.2", "az": 96.0, "d": 3.6, "h": 0.7, "mh": 1.15, "fov": 42.0}, {"t": "s2+0.25", "az": 130.0, "d": 3.3, "h": 0.5, "mh": 1.3, "fov": 44.0},
		 {"t": "c2+0.3", "az": 100.0, "d": 4.2, "h": 0.9, "mh": 1.2, "fov": 40.0}, {"t": "s3+0.2", "az": 62.0, "d": 3.4, "h": 0.3, "mh": 1.35, "fov": 46.0},
		 {"t": "fin", "az": 30.0, "d": 4.6, "h": 0.5, "mh": 1.2, "fov": 44.0}],
		{"desde": "s1-1.2", "hasta": "fin", "lentas": [["s2", 14, 0.35, 34]], "limpia": true, "espera": ["Gainer", "Cork", "Webster"]}]],
	"c_arc": ["arc", "_toma", ["Arc de Triomf", 44.0,
		[["veloz", 6.4], ["gesto", [Vector2(-1, 0)]], ["corre", 24], ["gesto", [Vector2(0, -1), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0), Vector2(1, 0)]], ["corre", 24], ["gesto", [Vector2(0.7, 0.7)]], ["corre", 62]],
		[{"t": "s1-1.0", "az": 196.0, "d": 3.0, "h": 0.45, "mh": 1.2, "ad": 1.2, "fov": 52.0}, {"t": "s1+0.2", "az": 130.0, "d": 3.4, "h": 0.4, "mh": 1.3, "fov": 46.0},
		 {"t": "s2", "az": 88.0, "d": 3.8, "h": 0.3, "mh": 1.3, "fov": 44.0}, {"t": "c2+0.2", "az": 50.0, "d": 3.6, "h": 0.5, "mh": 1.2, "fov": 44.0},
		 {"t": "s3+0.2", "az": 24.0, "d": 4.2, "h": 0.25, "mh": 1.35, "fov": 46.0}, {"t": "fin", "az": 8.0, "d": 5.5, "h": 0.3, "mh": 1.2, "fov": 42.0}],
		{"desde": "s1-0.6", "hasta": "fin", "lentas": [["s2", 26, 0.35, 30]], "limpia": true, "espera": ["Sideflip", "Piru 540", "Front Full"]}]],
	"c_sagrada": ["sagrada_f", "_toma", ["Basílica", 46.0,
		[["veloz", 6.4], ["gesto", [Vector2(0.7, -0.7), Vector2(1, 0)]], ["corre", 34], ["acro", "cadena:roundoff,bhs,double_back"], ["corre", 62]],
		[{"t": "s1-1.1", "az": 20.0, "d": 4.0, "h": 0.25, "mh": 1.3, "fov": 48.0}, {"t": "s1+0.3", "az": 62.0, "d": 3.4, "h": 0.3, "mh": 1.4, "fov": 46.0},
		 {"t": "c1+0.3", "az": 100.0, "d": 4.0, "h": 0.5, "mh": 1.2, "fov": 42.0}, {"t": "fin-1.6", "az": 92.0, "d": 4.6, "h": 0.3, "mh": 1.3, "fov": 44.0},
		 {"t": "fin", "az": 60.0, "d": 4.2, "h": 0.3, "mh": 1.3, "fov": 44.0}],
		{"desde": "s1-1.1", "hasta": "fin", "lentas": [["s1", 20, 0.35, 34]], "espera": ["Cork 720", "Round-off", "Double Backflip"]}]],
	"c_forum": ["forum", "_toma", ["Pèrgola", 44.0,
		[["veloz", 6.4], ["gesto", [Vector2(0, -1), Vector2(1, 0)]], ["corre", 24], ["gesto", [Vector2(0.7, -0.7), Vector2(1, 0)]], ["corre", 26], ["gesto", [Vector2(0, -1), Vector2.ZERO]], ["corre", 62]],
		[{"t": "s1-1.0", "az": 100.0, "d": 5.5, "h": 1.6, "mh": 1.1, "fov": 40.0}, {"t": "s1+0.2", "az": 80.0, "d": 3.6, "h": 0.3, "mh": 1.3, "fov": 44.0},
		 {"t": "s2+0.2", "az": 40.0, "d": 3.8, "h": 0.3, "mh": 1.3, "fov": 46.0}, {"t": "c2+0.3", "az": 80.0, "d": 4.4, "h": 0.6, "mh": 1.2, "fov": 42.0},
		 {"t": "s3+0.2", "az": 120.0, "d": 3.6, "h": 0.35, "mh": 1.3, "fov": 46.0}, {"t": "fin", "az": 150.0, "d": 4.0, "h": 0.8, "mh": 1.2, "ad": 1.5, "fov": 46.0}],
		{"desde": "s1-0.5", "hasta": "c3+0.7", "limpia": true, "espera": ["Cheat Gainer", "Cork 720", "Piru"]}]],
	"c_venecianes": ["mj", "_toma", ["Torres Venecianes", 40.0,
		[["veloz", 6.4], ["gesto", [Vector2(0, 1)]], ["corre", 26], ["gesto", [Vector2(0, -1)]], ["corre", 22], ["gesto", [Vector2(0.7, -0.7)]], ["corre", 62]],
		[{"t": "s1-1.0", "az": 40.0, "d": 4.4, "h": 0.25, "mh": 1.3, "fov": 46.0}, {"t": "s1+0.3", "az": 75.0, "d": 3.6, "h": 0.3, "mh": 1.4, "fov": 46.0},
		 {"t": "c1+0.3", "az": 110.0, "d": 3.8, "h": 0.5, "mh": 1.2, "fov": 44.0}, {"t": "s2+0.2", "az": 96.0, "d": 3.4, "h": 0.3, "mh": 1.35, "fov": 46.0},
		 {"t": "s3", "az": 70.0, "d": 3.6, "h": 0.3, "mh": 1.3, "fov": 46.0}, {"t": "fin", "az": 30.0, "d": 4.6, "h": 0.4, "mh": 1.2, "fov": 44.0}],
		{"desde": "s1-1.0", "hasta": "fin", "espera": ["Webster", "Gainer", "Cork"]}]],
	# --- RONDA 3: trucos de verdad, a ritmo humano y que se lean enteros (carrera → despegue → truco → recepción → sigue corriendo)
	"n_palau_t": ["?", "_gran", ["heroe_palau",
		[{"t": "s1-0.4", "az": 160.0, "d": 6.0, "h": 1.4, "mh": 0.9, "fov": 50.0, "sy": 1.0}, {"t": "s1+1.2", "az": 150.0, "d": 6.0, "h": 2.2, "mh": 0.6, "fov": 52.0, "sy": 1.0},
		 {"t": "c1", "az": 120.0, "d": 6.0, "h": 1.0, "mh": 0.8, "fov": 46.0, "sy": 1.0}, {"t": "fin", "az": 90.0, "d": 5.0, "h": 0.5, "mh": 0.9, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "s1-0.4", "hasta": "c1+1.0", "guarda": false, "limpia": true, "vuelo": [30, [Vector2(0, -1), Vector2(0, -1)], true]}]],
	"n_g_sag": ["?", "_salto", ["sagrada", [Vector2(0, -1)], true, 0, "trípode", {"lado": 1.0}]],
	"n_f_sag": ["?", "_salto", ["sagrada", [Vector2(0, 1)], true, 0, "trípode", {"lado": 1.0}]],
	"n_gg_cen": ["?", "_salto", ["centro", [Vector2(0, -1), Vector2(0, -1)], true, 0, "trípode", {"lado": 1.0}]],
	"n_gg_sag2": ["?", "_salto", ["sagrada2", [Vector2(0, -1), Vector2(0, -1)], true, 0, "trípode", {"lado": 1.0}]],
	"n_ff_arc": ["?", "_salto", ["arc", [Vector2(0, 1), Vector2(0, 1)], true, 0, "trípode", {"lado": 1.0}]],
	"n_gg_eix": ["?", "_salto", ["eix", [Vector2(0, -1), Vector2(0, -1)], true, 14, "trípode", {"lado": 1.0}]],
	"n_cc_cen": ["?", "_salto", ["centro", [Vector2(0.7, -0.7), Vector2(0.7, -0.7)], true, 22, "lado", {"lado": 1.0}]],
	"n_l_azo": ["?", "_salto", ["azoteas_centro", [Vector2(1, 0)], false, 22, "lado", {"lado": 1.0}]],
	"n_g_azo": ["?", "_salto", ["azoteas_sagrada", [Vector2(0, -1)], true, 0, "lado", {"lado": 1.0}]],
	"n_c_sag": ["?", "_salto", ["sagrada", [Vector2(0.7, -0.7)], true, 22, "lado", {"lado": -1.0}]],
	"n_muro": ["?", "_gran", ["wallgainer_catedral",
		[{"t": "s1-0.8", "az": 58.0, "d": 5.2, "h": 0.5, "mh": 1.1, "fov": 42.0}, {"t": "s1+0.3", "az": 66.0, "d": 4.8, "h": 0.6, "mh": 1.2, "fov": 42.0, "sy": 0.7}, {"t": "c1", "az": 80.0, "d": 4.6, "h": 0.5, "mh": 1.1, "fov": 42.0, "sy": 0.7}, {"t": "fin", "az": 96.0, "d": 5.0, "h": 0.6, "mh": 1.1, "fov": 42.0}],
		{"lado": -1.0, "desde": "s1-0.8", "hasta": "c1+0.9", "limpia": true}]],
	"n_muro_b": ["?", "_gran", ["wallgainer_batllo",
		[{"t": "s1-0.8", "az": 58.0, "d": 5.2, "h": 0.5, "mh": 1.1, "fov": 42.0}, {"t": "s1+0.3", "az": 66.0, "d": 4.8, "h": 0.6, "mh": 1.2, "fov": 42.0, "sy": 0.7}, {"t": "c1", "az": 80.0, "d": 4.6, "h": 0.5, "mh": 1.1, "fov": 42.0, "sy": 0.7}, {"t": "fin", "az": 96.0, "d": 5.0, "h": 0.6, "mh": 1.1, "fov": 42.0}],
		{"lado": 1.0, "desde": "s1-0.8", "hasta": "c1+0.9", "limpia": true}]],
	"n_moto": ["?", "_gran", ["kong_moto_espanya",
		[{"t": "s1-0.8", "az": 58.0, "d": 5.2, "h": 0.5, "mh": 1.1, "fov": 42.0}, {"t": "s1+0.3", "az": 66.0, "d": 4.8, "h": 0.6, "mh": 1.2, "fov": 42.0, "sy": 0.7}, {"t": "c1", "az": 80.0, "d": 4.6, "h": 0.5, "mh": 1.1, "fov": 42.0, "sy": 0.7}, {"t": "fin", "az": 96.0, "d": 5.0, "h": 0.6, "mh": 1.1, "fov": 42.0}],
		{"lado": 1.0, "desde": "s1-0.8", "hasta": "c1+0.9", "limpia": true}]],
	"n_moto2": ["?", "_gran", ["reverso_moto_espanya",
		[{"t": "s1-0.8", "az": 58.0, "d": 5.2, "h": 0.5, "mh": 1.1, "fov": 42.0}, {"t": "s1+0.3", "az": 66.0, "d": 4.8, "h": 0.6, "mh": 1.2, "fov": 42.0, "sy": 0.7}, {"t": "c1", "az": 80.0, "d": 4.6, "h": 0.5, "mh": 1.1, "fov": 42.0, "sy": 0.7}, {"t": "fin", "az": 96.0, "d": 5.0, "h": 0.6, "mh": 1.1, "fov": 42.0}],
		{"lado": -1.0, "desde": "s1-0.8", "hasta": "c1+0.9", "limpia": true}]],
	"n_walljump": ["?", "_gran", ["walljump_gracia",
		[{"t": "s1-0.8", "az": 58.0, "d": 5.2, "h": 0.5, "mh": 1.1, "fov": 42.0}, {"t": "s1+0.3", "az": 66.0, "d": 4.8, "h": 0.6, "mh": 1.2, "fov": 42.0, "sy": 0.7}, {"t": "c1", "az": 80.0, "d": 4.6, "h": 0.5, "mh": 1.1, "fov": 42.0, "sy": 0.7}, {"t": "fin", "az": 96.0, "d": 5.0, "h": 0.6, "mh": 1.1, "fov": 42.0}],
		{"lado": 1.0, "desde": "s1-0.8", "hasta": "c1+0.9", "limpia": true}]],
	"n_torre_cae": ["?", "_gran", ["heroe_triple_full",
		[{"t": "s1", "az": 112.0, "d": 7.0, "h": 1.2, "mh": 0.6, "fov": 44.0, "sy": 1.0}, {"t": "s1+1.4", "az": 98.0, "d": 6.0, "h": 0.6, "mh": 0.5, "fov": 42.0, "sy": 1.0},
		 {"t": "c1-0.2", "az": 70.0, "d": 6.5, "h": 0.0, "mh": 0.9, "fov": 42.0, "sy": 1.0}, {"t": "c1+0.8", "az": 56.0, "d": 5.5, "h": 0.5, "mh": 0.9, "fov": 42.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "s1+0.2", "hasta": "c1+0.9", "guarda": false, "limpia": true, "vuelo": [50, [Vector2(0, -1), Vector2(0, -1)], true]}]],
	"n_duo": ["?", "_salto", ["sagrada2", [Vector2(0, -1), Vector2(0, -1)], true, 0, "trípode", {"lado": 1.0, "sebas": true}]],
	"n_duo2": ["?", "_salto", ["sagrada", [Vector2(0, -1)], true, 0, "trípode", {"lado": 1.0, "sebas": true}]],
	# Montjuïc: por la avenida, con el Palau Nacional al fondo en lo alto
	"n_maria1": ["mj", "_calle", ["", "gainer_sola", "espalda", {"sitio": [-19.0, -215.0, 0.0, 1.0], "sol": [-0.5, 0.6, 0.45]}]],
	"n_maria2": ["mj", "_calle", ["", "webster_gainer", "espalda", {"sitio": [10.0, 60.0, 0.0, 1.0], "sol": [-0.5, 0.6, 0.45]}]],
	"n_maria3": ["mj", "_calle", ["", "side_cork", "cruza", {"sitio": [-10.0, 260.0, 0.0, -1.0], "sol": [0.5, 0.6, 0.45]}]],
	# LAS DEL MONTAJE (marca fija: salen igual siempre). Trucos enlazados en el bote, sin volver a arrancar entre uno y otro
	"z_g_azo": ["?", "_salto", ["azoteas_sagrada", [Vector2(0, 1), Vector2(0, 1)], false, 34, "lado", {"lado": 1.0, "desde": "s1-0.3", "hasta": "c1+0.9", "claves": [{"t": 0.0, "az": 60.0, "d": 6.4, "h": 1.1, "mh": 1.0, "fov": 42.0, "sy": 1.0}, {"t": "s1+0.6", "az": 76.0, "d": 5.6, "h": 0.3, "mh": 0.9, "fov": 42.0, "sy": 1.0}, {"t": "c1", "az": 68.0, "d": 5.4, "h": 0.5, "mh": 0.9, "fov": 42.0, "sy": 1.0}, {"t": "fin", "az": 52.0, "d": 5.4, "h": 0.6, "mh": 1.0, "fov": 42.0, "sy": 1.0}]}]],
	"z_l_azo": ["?", "_salto", ["azoteas_centro", [Vector2(1, 0)], false, 26, "lado", {"lado": 1.0, "desde": "s1-0.2", "claves": [{"t": 0.0, "az": 60.0, "d": 6.4, "h": 1.1, "mh": 1.0, "fov": 42.0, "sy": 1.0}, {"t": "s1+0.6", "az": 76.0, "d": 5.6, "h": 0.3, "mh": 0.9, "fov": 42.0, "sy": 1.0}, {"t": "c1", "az": 68.0, "d": 5.4, "h": 0.5, "mh": 0.9, "fov": 42.0, "sy": 1.0}, {"t": "fin", "az": 52.0, "d": 5.4, "h": 0.6, "mh": 1.0, "fov": 42.0, "sy": 1.0}]}]],
	"z_gg_cen": ["?", "_salto", ["centro", [Vector2(0, 1), Vector2(0, 1)], false, 36, "trípode", {"lado": 1.0, "desde": "s1-0.15"}]],
	"z_ff_arc": ["?", "_salto", ["arc", [Vector2(0, 1), Vector2(0, 1)], false, 72, "trípode", {"lado": 1.0, "desde": "s1+0.1", "hasta": "c1+0.9"}]],
	"z_gg_eix": ["?", "_salto", ["eix", [Vector2(0, 1), Vector2(0, 1)], false, 58, "trípode", {"lado": 1.0, "desde": "s1-0.1", "hasta": "c1+1.0"}]],
	"z_duo": ["?", "_salto", ["sagrada", [Vector2(0, 1)], false, 30, "frente", {"lado": 1.0, "sebas": true, "desde": "s1-1.7", "hasta": "c1+0.4", "claves": [{"t": 0.0, "az": 42.0, "d": 9.0, "h": 1.2, "mh": 1.0, "zoom": 5.2, "sy": 1.0}, {"t": "s1+0.6", "az": 46.0, "d": 8.0, "h": 0.2, "mh": 0.9, "zoom": 4.6, "sy": 1.0}, {"t": "c1", "az": 44.0, "d": 7.0, "h": 0.6, "mh": 0.9, "zoom": 4.4, "sy": 1.0}, {"t": "fin", "az": 38.0, "d": 6.5, "h": 0.7, "mh": 1.0, "zoom": 4.2, "sy": 1.0}]}]],
	"z_torre": ["?", "_gran", ["heroe_triple_full",
		[{"t": "s1", "az": 62.0, "d": 7.5, "h": 1.6, "mh": 0.6, "fov": 46.0, "sy": 1.0}, {"t": "s1+1.5", "az": 72.0, "d": 6.0, "h": 0.8, "mh": 0.5, "fov": 44.0, "sy": 1.0},
		 {"t": "c1-0.2", "az": 60.0, "d": 6.0, "h": 0.2, "mh": 0.9, "fov": 44.0, "sy": 1.0}, {"t": "c1+1.0", "az": 48.0, "d": 5.0, "h": 0.5, "mh": 0.9, "fov": 44.0, "sy": 1.0}],
		{"lado": 1.0, "desde": "c1-3.6", "hasta": "c1+1.2", "sol": [0.62, 0.5, 0.42], "guarda": false, "trazada": true, "limpia": true, "vuelo": [50, [Vector2(0, 1), Vector2(0, 1)], true]}]],
	"z_moto": ["?", "_gran", ["kong_moto_espanya",
		[{"t": "s1-0.8", "az": 58.0, "d": 5.0, "h": 0.5, "mh": 1.1, "fov": 42.0}, {"t": "s1+0.3", "az": 68.0, "d": 4.6, "h": 0.6, "mh": 1.15, "fov": 42.0, "sy": 0.6}, {"t": "fin", "az": 88.0, "d": 4.8, "h": 0.9, "mh": 1.1, "fov": 42.0}],
		{"lado": 1.0, "desde": "s1-0.9", "hasta": "c1+0.4", "trazada": true, "limpia": true}]],
	# CALLE, con la inercia bien puesta (marca fija: la toma sale igual siempre)
	"z_venecianes": ["mj", "_calle", ["", "ad_giro", "heroica", {"sitio": [6.98, -279.2, -0.5, -0.866], "guarda": false, "espera": ["Front"]}]],
	"z_macba": ["centro", "_calle", ["", "ad_giro", "grua", {"sitio": [-287.2, -337.4, 1, 0], "guarda": false, "espera": ["Front"]}]],
	"z_raval": ["centro", "_calle", ["", "ad_ad", "lejana", {"sitio": [-366.94, 255.1, 0.5, -0.866], "guarda": false, "espera": ["Front"]}]],
	"z_batllo": ["eix", "_calle", ["", "ad_lado", "detras", {"sitio": [-12.76, -316.47, -0.966, 0.259], "guarda": false, "espera": ["Front"]}]],
	"z_rambla": ["centro", "_calle", ["", "ad_giro", "heroica", {"sitio": [-88.8, 470, 0, -1], "guarda": false, "espera": ["Front"]}]],
	"z_catedral": ["centro", "_calle", ["", "ad_ad", "combo2", {"sitio": [329.2, 88.2, 0.966, 0.259], "guarda": false, "espera": ["Front"]}]],
	"z_sagrada": ["sagrada_f", "_calle", ["", "ro_ff_doble", "lejana", {"sitio": [2.0, 38.2, 1, 0], "guarda": false, "espera": ["Round-off"]}]],
	"z_arc": ["arc", "_calle", ["", "ro_tirabuzon", "grua", {"sitio": [-53.7, -23.0, 0, 1], "guarda": false, "espera": ["Round-off"]}]],
	"z_forum": ["forum", "_calle", ["", "ro_plancha", "lejana", {"sitio": [290.0, 79.5, 0.866, 0.5], "guarda": false, "espera": ["Round-off"]}]],
	"v_salto": ["?", "_salto", ["azoteas_centro", [], true, 0, "lado", {"lado": 1.0, "pov": true, "desde": "s1-1.0", "hasta": "c1+0.55", "espera": []}]],
	"v_moto": ["?", "_gran", ["kong_moto_espanya", [{"t": 0.0, "az": 90.0}, {"t": "fin", "az": 90.0}], {"lado": 1.0, "pov": true, "guarda": false, "desde": "s1-0.8", "hasta": "c1+0.6", "limpia": true}]],
	"v_pared": ["?", "_gran", ["walljump_catedral", [{"t": 0.0, "az": 90.0}, {"t": "fin", "az": 90.0}], {"lado": 1.0, "pov": true, "guarda": false, "desde": "s1-0.9", "hasta": "c1+0.6", "limpia": true}]],
	"v_barras": ["?", "_gran", ["cadena", [{"t": 0.0, "az": 90.0}, {"t": "fin", "az": 90.0}], {"lado": 1.0, "pov": true, "guarda": false, "desde": 0.6, "hasta": 4.2, "limpia": true, "mobiliario": true}]],
	"z_muro": ["?", "_gran", ["wallgainer_catedral",
		[{"t": "s1-0.9", "az": 64.0, "d": 4.6, "h": 0.35, "mh": 1.15, "fov": 48.0}, {"t": "s1+0.4", "az": 82.0, "d": 4.2, "h": 0.2, "mh": 1.3, "fov": 50.0, "sy": 0.5}, {"t": "c1+0.3", "az": 112.0, "d": 4.6, "h": 0.4, "mh": 1.2, "fov": 48.0, "sy": 0.5}, {"t": "fin", "az": 124.0, "d": 4.8, "h": 0.5, "mh": 1.2, "fov": 48.0}],
		{"lado": -1.0, "desde": "s1-0.9", "hasta": 4.4, "guarda": false, "trazada": true, "limpia": true, "espera": ["Wall Run"]}]],
	"z_coche": ["?", "_gran", ["kongup_coche",
		[{"t": 0.3, "az": 20.0, "d": 5.0, "h": 0.2, "mh": 1.3, "fov": 50.0, "sy": 0.5}, {"t": 1.4, "az": 44.0, "d": 4.0, "h": 0.25, "mh": 1.4, "fov": 50.0, "sy": 0.5}, {"t": 2.9, "az": 92.0, "d": 4.4, "h": 0.5, "mh": 1.2, "fov": 48.0, "sy": 0.5}],
		{"lado": -1.0, "desde": 0.5, "hasta": 2.8, "guarda": false, "trazada": true, "limpia": true}]],
	# --- COMBOS ENTEROS (la lista de Sebastián), cada uno en un plano seguido
	"k_ven": ["mj", "_combo", ["side_ro_piru_34_triple", [6.98, -279.2, -0.5, -0.866], "heroica", {"sol": [0.35, 0.75, 0.5]}]],
	"k_mac": ["centro", "_combo", ["cork_st_cork_34_ro_2piru", [-287.2, -337.4, 1, 0], "grua", {}]],
	"k_rav": ["centro", "_combo", ["webster_rudi_ro_2piru5", [-366.94, 255.1, 0.5, -0.866], "combo", {}]],
	"k_bat": ["eix", "_combo", ["cork_in_back_ro_doble_piru", [-12.76, -316.47, -0.966, 0.259], "combo2", {}]],
	"k_ram": ["centro", "_combo", ["webster_ro_doble_back", [-88.8, 472, 0, -1], "heroica", {}]],
	"k_sag": ["sagrada_f", "_combo", ["doble_piru_st_cork_medio_ro_triple", [2.0, 38.2, 1, 0], "combo", {}]],
	"k_arc": ["arc", "_combo", ["piru_st_back_st_doble_piru", [-53.7, -23.0, 0, 1], "grua", {"mano": -1}]],
	"k_for": ["forum", "_combo", ["doble_cork_34_chutada", [290.0, 79.5, 0.866, 0.5], "lejana", {}]],
	"k_cat": ["centro", "_combo", ["rudi_back", [329.2, 88.2, 0.966, 0.259], "combo2", {}]],
	"q_pared": ["?", "_arranca", ["pared_2piru_st_piru_34_triple", [{"t": 0.0, "az": 50.0, "d": 4.8, "h": 0.3, "mh": 1.2, "fov": 50.0, "sy": 0.5}, {"t": "fin-3.4", "az": 78.0, "d": 4.4, "h": 0.25, "mh": 1.25, "fov": 50.0, "sy": 0.5}, {"t": "fin", "az": 88.0, "d": 3.6, "h": 0.45, "mh": 1.15, "fov": 52.0, "sy": 0.5}], {"lado": -1.0}]],
	"q_barra2": ["?", "_arranca", ["barra_doble_back", [{"t": 0.0, "az": 118.0, "d": 6.2, "h": 0.9, "mh": 0.9, "fov": 46.0, "sy": 1.0}, {"t": "fin-3.0", "az": 92.0, "d": 5.6, "h": 0.3, "mh": 1.0, "fov": 46.0, "sy": 1.0}, {"t": "fin", "az": 58.0, "d": 5.2, "h": 0.5, "mh": 1.1, "fov": 46.0, "sy": 1.0}], {"lado": 1.0, "desde": "fin-4.2"}]],
	"q_barra3": ["?", "_arranca", ["barra_2piru_st_2piru_34_side", [{"t": 0.0, "az": 118.0, "d": 6.2, "h": 0.9, "mh": 0.9, "fov": 46.0, "sy": 1.0}, {"t": "fin-3.0", "az": 92.0, "d": 5.6, "h": 0.3, "mh": 1.0, "fov": 46.0, "sy": 1.0}, {"t": "fin", "az": 58.0, "d": 5.2, "h": 0.5, "mh": 1.1, "fov": 46.0, "sy": 1.0}], {"lado": 1.0, "desde": "fin-6.4"}]],
	"q_kong": ["?", "_arranca", ["kong_in_piru", "combo", {"lado": 1.0}]],
	# LAS DOS FORMAS de ORIGINS (ancestral y oscura) en mitad de un combo
	"f_anc": ["centro", "_combo", ["webster_rudi_ro_2piru5", [-366.94, 255.1, 0.5, -0.866], "forma", {"formas": [["s1+0.12", 1], ["s2-0.05", 3]]}]],
	"f_osc": ["centro", "_combo", ["webster_rudi_ro_2piru5", [-366.94, 255.1, 0.5, -0.866], "forma", {"formas": [["s1+0.12", 2], ["s2-0.05", 3]]}]],
	"f_cara_a": ["centro", "_toma", ["", 14.0, [["anda", 230]], [{"t": 0.0, "az": 24.0, "d": 1.75, "h": 1.5, "mh": 1.5, "ad": 0.0, "fov": 40.0, "sy": 1.0}, {"t": 1.6, "az": 12.0, "d": 1.45, "h": 1.5, "mh": 1.54, "ad": 0.0, "fov": 38.0, "sy": 1.0}, {"t": "fin", "az": -14.0, "d": 1.7, "h": 1.45, "mh": 1.5, "ad": 0.0, "fov": 40.0, "sy": 1.0}], {"sitio": [-366.94, 255.1, 0.5, -0.866], "trazada": true, "limpia": true, "desde": 0.5, "hasta": "fin-0.1", "formas": [[1.25, 1]]}]],
	"f_cara_o": ["centro", "_toma", ["", 14.0, [["anda", 230]], [{"t": 0.0, "az": 24.0, "d": 1.75, "h": 1.5, "mh": 1.5, "ad": 0.0, "fov": 40.0, "sy": 1.0}, {"t": 1.6, "az": 12.0, "d": 1.45, "h": 1.5, "mh": 1.54, "ad": 0.0, "fov": 38.0, "sy": 1.0}, {"t": "fin", "az": -14.0, "d": 1.7, "h": 1.45, "mh": 1.5, "ad": 0.0, "fov": 40.0, "sy": 1.0}], {"sitio": [-366.94, 255.1, 0.5, -0.866], "trazada": true, "limpia": true, "desde": 0.5, "hasta": "fin-0.1", "formas": [[1.25, 2]]}]],
	"prueba": ["sagrada_f", "_prueba", ["Basílica"]],
	# herramienta: qué monumentos tienen una recta llana para rodar (no graba nada)
	"e_mj": ["mj", "_explora", [["Palau Nacional", "Font de la Plaça", "CaixaForum", "Arenas", "Alfons XIII", "Mies", "Albéniz", "Mercat de les Flors", "Cartogràfic", "Victòria Eugènia", "Metal·lúrgia", "Venecianes"]]],
	"e_centro": ["centro", "_explora", [["Boqueria", "Liceu", "Museu d'Art", "Santa Maria del Pi", "Palau Reial Major", "Casa de la Ciutat", "Catedral de la Santa", "Santa Caterina", "Betlem", "Teatre Principal", "Francesc Macià", "Barceló Raval", "Bruno Cuadros"]]],
	"e_eix": ["eix", "_explora", [["Batlló", "Malagrida", "Universitat de Barcelona", "Sagrat Cor", "Puig Colom", "Palace Hotel"]]],
	"e_arc": ["arc", "_explora", [["Arc de Triomf", "Tres Dragons", "Estació del Nord", "Palau de Justícia"]]],
	"e_forum": ["forum", "_explora", [["Edifici Fòrum", "Bosc de columnes", "Pèrgola", "Ocellets", "Port Fòrum", "Auditoris"]]],
	"retrato": ["centro", "_retrato", ["Catedral"]],
	"arranque": ["arc", "_arranque", ["Arc de Triomf"]],
	"pareja_lateral": ["arc", "_pareja", ["Arc de Triomf", "lateral"]],
	"pareja_frontal": ["forum", "_pareja", ["Pèrgola", "frontal"]],
	"final": ["arc", "_final", ["Arc de Triomf"]],
	"r_esprint_freno": ["?", "_receta", ["esprint_freno", "lateral", [3.4, 0.55, 0.0, 0.0], 0, 330, true]],
	"r_pivote": ["?", "_receta", ["pivote", "lateral", [5.5, 0.9, 0.0, 0.0], 60, 480, false]],
	"r_vault_kong": ["?", "_receta", ["vault_kong", "fija", [3.2, 0.6, 9.5, 0.0], 20, 170, false]],
	"r_vault_speed": ["?", "_receta", ["vault_speed", "lateral", [4.2, 0.8, 0.0, 0.0], 30, 180, false]],
	"r_doble_kong": ["?", "_receta", ["doble_kong", "fija", [3.0, 0.6, 9.0, 0.0], 20, 190, false]],
	"r_precision": ["?", "_receta", ["precision_pilares", "lateral", [5.2, 1.5, 0.0, 0.0], 30, 330, false]],
	"r_wallrun": ["?", "_receta", ["wallrun", "fija", [1.6, 0.9, 12.5, -1.0], 30, 190, false]],
	"r_wallrun_salto": ["?", "_receta", ["wallrun_salto", "trasera", [3.6, 1.3, 0.0, -1.0], 20, 215, false]],
	"r_wallflip": ["?", "_receta", ["wallflip", "fija", [2.2, 0.8, 14.0, -1.0], 40, 220, false]],
	"r_tictac": ["?", "_receta", ["tictac", "lateral", [4.0, 0.9, 0.0, 0.0], 20, 190, false]],
	"r_trepa": ["?", "_receta", ["trepa_muro", "lateral", [6.0, 1.8, 0.0, 0.0], 30, 330, false]],
	"r_barras": ["?", "_receta", ["barras", "lateral", [5.0, 1.7, 0.0, 0.0], 10, 300, false]],
	"r_muscle_up": ["?", "_receta", ["muscle_up", "lateral", [4.5, 1.9, 0.0, 0.0], 10, 330, false]],
	"r_baranda": ["?", "_receta", ["baranda", "lateral", [4.6, 1.0, 0.0, 0.0], 20, 330, false]],
	"r_cadena": ["?", "_receta", ["cadena", "lateral", [6.0, 0.6, 0.0, 0.0], 0, 360, false]],
	"r_viga": ["?", "_receta", ["viga", "dron", [5.0, 2.6, 0.0, 0.0], 100, 400, false]],
	"r_azotea_salto": ["?", "_receta", ["azotea_salto", "dron", [4.4, 1.7, 0.0, 0.0], 40, 280, false]],
	"r_azotea_rueda": ["?", "_receta", ["azotea_rueda", "lateral", [6.0, 1.2, 0.0, 0.0], 60, 240, false]],
	"r_tobogan": ["?", "_receta", ["tobogan", "frontal", [6.5, 0.2, 0.0, 0.0], 150, 420, false]],
	"r_kipup": ["?", "_receta", ["caida_kipup", "lateral", [4.2, 0.8, 0.0, 0.0], 20, 230, false]],
	"r_heroe": ["?", "_receta", ["heroe", "heroe", [5.5, 0.35, 0.0, 0.0], 20, 460, false]],
	"r_caida_rueda": ["?", "_receta", ["caida_rueda", "lateral", [5.0, 1.0, 0.0, 0.0], 40, 200, false]],
	"final_sagrada": ["sagrada_f", "_final", ["Basílica"]],
}

var game: Node
var run: BcnRun
var pl: PlayerController
var sebas: Companero
var ojo: Camera3D
var out := ""
var cada := 1
var _formas: Array = []                 # [segundo, FormaPoder.ANCESTRAL / OSCURA / 0 apaga, hecho]
var _forma: FormaPoder = null
var _mide_p := Vector3.ZERO
var _postura := 0
var _fuera := 0                          # fotogramas en los que el atleta no está en cuadro o está escondido
var _rueda_quieta := 0
var _mc_p := Vector3.ZERO
var _mc_v := Vector3.ZERO
var _mc_d := Vector3.ZERO
var _mc_wa := 0.0
var _mc_a := 0.0                         # mayor salto de velocidad de la cámara (m/s en un fotograma)
var _mc_w := 0.0                         # mayor salto de giro (grados/s en un fotograma)
var _mc_n := 0
var _mide := false                      # --mide: velocidad del atleta fotograma a fotograma
var seco := false                       # --seco: ensayo sin dibujar (se puede en headless)
var paso_f := 1                         # 1: 60 fotogramas por segundo (lo normal) · 2: 30 (--fps=30)
var n := 0
var tt := 0.0                           # segundos de vídeo rodados
var ev: Array = []                      # [t, tipo, valor]: lo que suena
var hechos: Array = []                  # los movimientos que el juego ha reconocido
var _cam := Callable()                  # func() -> [pos, mira, fov]
var _fin := false                       # el piloto ha acabado
var _paso := 0.0
var _aire := false
var _ps := Vector3.ZERO                 # el atleta, suavizado (para que la cámara no tiemble con cada zancada)
var _con_sebas := false
var _guardar := true                    # la cámara se aparta de lo que tenga delante (en las aéreas no hace falta: va por el aire)
var SOL := Vector3(0.652, 0.30, -0.758)
var _trastos: PackedVector2Array = []
var _barras: PackedVector2Array = []

# ------------------------------------------------------------------ utilidades del sitio

func f(k: int) -> void:
	for i in k:
		await get_tree().physics_frame

func _suelo(p: Vector3) -> Vector3:
	var r := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 60.0, p + Vector3.DOWN * 80.0, 1))
	return r.position if not r.is_empty() else p

func _rayo(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	var fuera: Array[RID] = [pl.get_rid()]
	q.exclude = fuera
	return pl.get_world_3d().direct_space_state.intersect_ray(q)

func _ve(a: Vector3, b: Vector3) -> bool:
	return _rayo(a, b).is_empty()

func _libre(de: Vector3, dir: Vector3, tope: float) -> float:
	var r := _rayo(de, de + dir * tope)
	return tope if r.is_empty() else de.distance_to(r.position)

func _apunta_trastos(centro: Vector3, radio: float) -> void:
	_trastos.clear()
	var cola: Array = [game]
	while not cola.is_empty():
		var nd: Node = cola.pop_back()
		for h in nd.get_children():
			cola.append(h)
		if nd is MultiMeshInstance3D and (nd as MultiMeshInstance3D).is_visible_in_tree() and (nd as MultiMeshInstance3D).multimesh != null:
			var mm := (nd as MultiMeshInstance3D).multimesh
			if mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D:
				continue
			var caja := mm.mesh.get_aabb()
			if caja.size.y < 0.4 or minf(caja.size.x, caja.size.z) < 0.08:
				continue
			var cuenta := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			for i in cuenta:
				var o := (nd as MultiMeshInstance3D).global_transform * mm.get_instance_transform(i) * caja.get_center()
				if absf(o.x - centro.x) < radio and absf(o.z - centro.z) < radio:
					_trastos.append(Vector2(o.x, o.z))

func _pasillo(nube: PackedVector2Array, de: Vector3, a: Vector3, ancho: float) -> bool:
	var a2 := Vector2(de.x, de.z)
	var d2 := Vector2(a.x, a.z) - a2
	var l2 := d2.length_squared()
	for q in nube:
		var u := clampf((q - a2).dot(d2) / l2, 0.0, 1.0)
		if (a2 + d2 * u).distance_to(q) < ancho:
			return false
	return true

## Nada por encima del camino (barras, ramas, cables): el atleta se agarra solo a lo que le pase a mano en el aire
func _techo_libre(c: Vector3, dir: Vector3, largo: float) -> bool:
	var esp := pl.get_world_3d().direct_space_state
	var lado := dir.cross(Vector3.UP)
	var d := -2.0
	while d <= largo:
		for l: float in [-0.7, 0.0, 0.7]:
			var q := PhysicsRayQueryParameters3D.create(c + dir * d + lado * l + Vector3.UP * 5.2, c + dir * d + lado * l + Vector3.UP * 1.25, 0xFFFFFFFF)
			var fuera: Array[RID] = [pl.get_rid()]
			q.exclude = fuera
			if not esp.intersect_ray(q).is_empty():
				return false
		d += 0.3
	return true

## El monumento (por un trozo de su nombre en el mapa): dónde está y cuánto levanta
func _monumento(trozo: String) -> Dictionary:
	var lugar := Vector3.ZERO
	for st: Dictionary in run.distrito.man.get("sitios", []):
		if String(st.nombre).contains(trozo):
			lugar = Vector3(float(st.x), float(st.y), float(st.z))
			break
	await _ve_a(_suelo(lugar + Vector3(14, 0, 14)), 150)
	var base := _suelo(lugar + Vector3(30, 0, 30)).y
	var alto := 8.0
	for dx in [-16.0, -8.0, 0.0, 8.0, 16.0]:
		for dz in [-16.0, -8.0, 0.0, 8.0, 16.0]:
			var rr := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(lugar + Vector3(dx, 420.0, dz), lugar + Vector3(dx, -20.0, dz), 1))
			if not rr.is_empty():
				alto = maxf(alto, (rr.position as Vector3).y - base)
	return {"lugar": Vector3(lugar.x, base, lugar.z), "alto": minf(alto, 175.0)}

## Un sitio llano y despejado cerca del monumento, con `carrera` metros libres y el monumento a la vista
var _sentido := 0.0                     # 1: en pantalla siempre corre hacia la derecha
func _explanada(m: Dictionary, carrera: float) -> Dictionary:
	var lugar: Vector3 = m.lugar
	_apunta_trastos(lugar, 140.0)
	var mejor := {}
	var nota := -1.0
	var cuenta := [0, 0, 0, 0, 0, 0]           # por qué se descartan: muro, suelo, trastos, barras, cámara, sombra
	for lejos: float in ([16.0, 20.0, 25.0] if carrera < 20.0 else []) + [30.0, 36.0, 42.0, 48.0, 55.0, 62.0, 70.0, 78.0, 87.0, 96.0, 106.0, 118.0, 130.0]:
		for k in 36:
			var an := TAU * k / 36.0
			var r := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(lugar.x + cos(an) * lejos, lugar.y + 4.0, lugar.z + sin(an) * lejos), Vector3(lugar.x + cos(an) * lejos, lugar.y - 7.0, lugar.z + sin(an) * lejos), 1))
			if r.is_empty() or (r.normal as Vector3).y < 0.9:
				continue
			var c: Vector3 = r.position
			if absf(c.y - lugar.y) > 3.5:
				continue                                   # a pie de calle: nada de tejados ni terrazas del propio monumento
			var se_ve := _ve(c + Vector3.UP * 1.6, lugar + Vector3.UP * (float(m.alto) + 2.0))
			var al := lugar - c
			al.y = 0.0
			al = al.normalized()
			for j in 24:
				var dir := Vector3(cos(TAU * j / 24.0), 0, sin(TAU * j / 24.0))
				if absf(dir.dot(al)) > 0.72 or _sentido * dir.dot(al.cross(Vector3.UP)) < 0.0:
					continue                               # se corre de lado al monumento: queda detrás, en el plano lateral
				var ok := true
				for h: float in [0.35, 1.0, 1.7, 2.6]:
					if _libre(c + Vector3.UP * h - dir * 2.0, dir, carrera + 4.0) < carrera + 3.5:
						ok = false
				if not ok:
					cuenta[0] += 1
					continue
				for paso: float in [0.0, 4.0, 8.0, 12.0, 16.0, 20.0]:
					if paso > carrera:
						break
					var rs := _rayo(c + dir * paso + Vector3.UP * 1.5, c + dir * paso + Vector3.DOWN * 1.5)
					if rs.is_empty() or absf((rs.position as Vector3).y - c.y) > 0.2:
						ok = false
				if not ok:
					cuenta[1] += 1
					continue
				if not _pasillo(_trastos, c - dir * 2.0, c + dir * (carrera + 2.0), 1.7):
					cuenta[2] += 1
					continue
				var tapa := false                          # nada entre la cámara y él: ni árboles, ni farolas, ni puestos
				for la: float in [1.6, 2.8, 4.0, 5.2]:
					tapa = tapa or not _pasillo(_trastos, c - al * la - dir * 1.0, c - al * la + dir * (carrera + 3.0), 0.95)
				if tapa:
					cuenta[5] += 1
					continue
				if not _pasillo(_barras, c - dir * 2.0, c + dir * (carrera + 7.0), 2.2) or not _techo_libre(c, dir, carrera + 7.0):
					cuenta[3] += 1
					continue
				var hueco := minf(_libre(c + dir * carrera * 0.5 + Vector3.UP, -al, 12.0), _libre(c + Vector3.UP, -al, 12.0))
				if hueco < 5.0:
					cuenta[4] += 1
					continue                               # la cámara va del lado contrario al monumento: que quepa
				var pts := (1.3 - lejos / 260.0) * (0.5 + hueco / 24.0) * (1.0 - absf(dir.dot(al)) * 0.6) * (1.0 if se_ve else 0.3)
				if pts > nota:
					nota = pts
					mejor = {"sitio": c, "rumbo": dir, "al": al, "hueco": hueco}
	print("EXPLANADA ", mejor, " nota ", nota, " descartes ", cuenta)
	return mejor

## El sol, puesto para este plano: bajo y de tres cuartos, por el lado de la cámara, y que dé de lleno en la carrera
func _pon_sol(c: Vector3, dir: Vector3, largo: float, lado: Vector3) -> void:
	if BcnDistrito.noche:
		return
	var mejor := SOL
	var nota := -1.0
	for alto: float in [0.36, 0.5, 0.7]:
		for k in 18:
			var an := TAU * k / 18.0
			var sol := Vector3(cos(an), alto, sin(an)).normalized()
			var da := 0
			for paso: float in [0.0, largo * 0.35, largo * 0.7, largo]:
				if _ve(c + dir * paso + Vector3.UP * 1.2, c + dir * paso + Vector3.UP * 1.2 + sol * 400.0):
					da += 1
			var llano := Vector3(sol.x, 0, sol.z).normalized()
			var pts := da * 10.0 + (1.0 - absf(llano.dot(lado) - 0.45)) * 3.0 + absf(llano.dot(dir)) * 1.5 - alto * 4.0
			if pts > nota:
				nota = pts
				mejor = sol
	SOL = mejor
	(game.sun as DirectionalLight3D).basis = Basis.looking_at(-SOL)
	print("SOL ", SOL, " nota ", nota)

func _ve_a(p: Vector3, espera := 100, mira := Vector3.FORWARD) -> void:
	run.distrito.reparte(p, true)
	pl.set_spawn(Transform3D(Basis(), p + Vector3.UP * 0.3), mira)
	pl.respawn()
	pl.camera_yaw = atan2(-mira.x, -mira.z)
	for i in espera:
		await get_tree().physics_frame
		if _con_sebas:
			sebas.vive(1.0 / 60.0, false)
	_ps = pl.global_position

## En el tráiler la ciudad sale sin la capa de mobiliario de parkour (farolas de brazos, banderines) en los planos de plaza
func _mobiliario(se_ve: bool) -> void:
	var cola: Array = [game]
	while not cola.is_empty():
		var nd: Node = cola.pop_back()
		for h in nd.get_children():
			cola.append(h)
		if nd is MeshInstance3D and String(nd.name).contains("parkour_detalle"):
			(nd as MeshInstance3D).visible = se_ve

# ------------------------------------------------------------------ el mando (lo mismo que mandan los botones del juego)

var m_move := Vector2.ZERO              # joystick izquierdo (y = adelante, según hacia dónde mira la cámara del juego)
var m_sprint := false
var m_jump := false                     # SALTO (un toque)
var m_jump_held := false
var m_flick := Vector2.ZERO             # el gesto de mortal sobre SALTO (un toque)
var m_kick := false                     # segundo toque de SALTO en el aire: giro
var acro: Acrobata                      # las cadenas de suelo (rondada, flic-flac…) las lleva ella

var _rec := {}                          # la receta de parkour que se está rodando (RecetasBcn)
var _rec_f := 0
func _mando(i: InputIntent, x: int) -> void:
	if not _rec.is_empty():
		if _rec_f < int(_rec.frames):
			(_rec.mando as Callable).call(i, _rec_f, pl)
		_rec_f += 1
		return
	if _combinado != null:
		_combinado.mando(i)
		return
	if acro != null and not acro.libre():
		acro.mando(i, x)
		return
	i.move = m_move
	i.sprint = m_sprint
	i.jump_held = m_jump_held
	i.tuck = false; i.action_held = false; i.rot = Vector2.ZERO; i.twist = 0.0
	if m_jump:
		i.jump_pressed = true
		m_jump = false
	if m_flick != Vector2.ZERO:
		i.flick = m_flick
		m_flick = Vector2.ZERO
	if m_kick:
		i.kick = true
		m_kick = false

func joystick(si: bool) -> void:
	m_move = Vector2(0, 1) if si else Vector2.ZERO
	m_sprint = si

## SALTO y gesto: cada gesto es un mortal; Vector2.ZERO = otro toque de SALTO en el aire (giro)
func gesto(gestos: Array) -> void:
	Settings.trick_controls = 1                      # «solo gestos»: las diagonales son cork y aerial
	var d0: Vector2 = gestos[0]
	m_jump = true
	if d0 != Vector2.ZERO:
		m_flick = d0.normalized()
	else:
		await f(9)
		m_kick = true
	for si in range(1, gestos.size()):
		await f(10 if gestos.size() <= 2 else 6)
		var dv: Vector2 = gestos[si]
		if dv == Vector2.ZERO:
			m_kick = true
		else:
			m_flick = dv.normalized()
	await tierra()

## Espera a que despegue y vuelva a pisar
func tierra() -> void:
	var volo := false
	for i in 260:
		await f(1)
		if pl.state in [S.AIR, S.SKILL]:
			volo = true
		elif volo:
			return

# ------------------------------------------------------------------ rodar

## La cámara no atraviesa nada: si hay algo entre ella y a quien mira, se queda delante de eso
var _tapado := 0
var _corr := Vector3.ZERO
func _guarda(pos: Vector3, mira: Vector3) -> Vector3:
	# Un poste que cruza por delante un instante es cine; lo que no puede ser es quedarse detrás de un muro. Solo se
	# corrige si lleva tapada un rato, y sin saltos: la corrección entra y sale poco a poco.
	var quiere := Vector3.ZERO
	var r := _rayo(mira, pos)
	var pies := pl.global_position + Vector3.UP * 0.25
	if not r.is_empty() or not _ve(pos, pies):
		_tapado += 1
	else:
		_tapado = 0
	if _tapado >= 8:
		var p2 := pos
		for k in 7:
			if _ve(p2, pies):
				break
			p2.y += 0.35
		var r2 := _rayo(mira, p2)
		if not r2.is_empty():
			p2 = (r2.position as Vector3) + (mira - p2).normalized() * 0.4
		quiere = p2 - pos
	_corr = _corr.lerp(quiere, 0.12)
	pos += _corr
	var s := _rayo(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 0.3)
	if not s.is_empty():
		pos.y = maxf(pos.y, (s.position as Vector3).y + 0.3)
	return pos

## Nadie se planta delante del objetivo: el vecino que vaya a taparlo se retira antes de entrar en cuadro
func _despeja(cam: Vector3, mira: Vector3) -> void:
	if run.trafico != null:                            # ningún coche se cruza por delante del objetivo ni pisa la toma
		for i in range(run.trafico.V.size() - 1, -1, -1):
			var x: Vector3 = run.trafico.V[i].x
			if x.distance_to(cam) < 16.0 or x.distance_to(pl.global_position) < 14.0:
				run.trafico._quita(i)
	if run.gente == null:
		return
	var eje := (mira - cam)
	var largo := eje.length()
	eje /= maxf(largo, 0.01)
	for a: Dictionary in run.gente.L.duplicate():
		var q: Vector3 = a.p
		var d := q + Vector3.UP * 0.9 - cam
		var s := clampf(d.dot(eje), 0.0, largo)
		var fuera := (d - eje * s).length()
		if d.length() < 7.0 or (fuera < 1.6 and s < largo - 1.5) or q.distance_to(pl.global_position) < 2.2:
			run.gente._quita(a)

func _suena() -> void:
	var v := Vector3(pl.velocity.x, 0, pl.velocity.z).length()
	if pl.state == S.GROUND and v > 1.0:
		_paso += v / 60.0 * Engine.time_scale
		var zancada := lerpf(0.72, 1.25, clampf(v / 8.0, 0.0, 1.0))
		if _paso >= zancada:
			_paso = 0.0
			ev.append([snappedf(tt, 0.001), "paso", snappedf(v, 0.1)])
	var aire: bool = pl.state == S.AIR
	if aire != _aire:
		_aire = aire
		ev.append([snappedf(tt, 0.001), "aire_ini" if aire else "aire_fin", 0])
		if aire:
			ev.append([snappedf(tt, 0.001), "salto", 0])
			_y_salto = pl.global_position.y
		elif tt - _golpe_t > 0.4:
			_golpe_t = tt
			_golpe_f = clampf((_y_salto - pl.global_position.y) / 6.0 + 0.25, 0.25, 1.6)
	var vuela: bool = pl.state in [S.AIR, S.SKILL] and not pl.is_on_floor()
	if vuela != _vuela:
		_vuela = vuela
		if hitos.is_empty() or tt - float(hitos[-1][0]) > 0.12 or String(hitos[-1][1]) != ("s" if vuela else "c"):
			hitos.append([tt, "s" if vuela else "c"])
			if _ensayo:
				var rel := pl.global_position - _d_sitio
				print("  HITO ", "s" if vuela else "c", " t=", snappedf(tt, 0.01), " adelante ", snappedf(rel.dot(_d_rumbo), 0.1), " lado ", snappedf(rel.dot(_d_lado), 0.1), " alto ", snappedf(rel.y, 0.1))

## Rueda hasta que el piloto acabe (más una cola) o hasta `tope` segundos de vídeo
func rueda(tope: float, cola := 0.5) -> void:
	if not seco and n == 0 and not _ensayo:         # un fotograma de calentamiento, que no se guarda
		var c0: Array = _cam.call()
		ojo.look_at_from_position(c0[0], c0[1], Vector3.UP)
		ojo.fov = c0[2]
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
	var k := 0
	var resto := -1.0
	while tt < tope:
		await get_tree().physics_frame
		k += 1
		if _con_sebas:
			sebas.vive(Engine.time_scale / 60.0, false)
		run.distrito.reparte(pl.global_position)
		if game.camera.rig != null:
			game.camera.rig.visible = true                 # la cámara del juego lo esconde si la tiene pegada a la cabeza, y aquí está apagada
		_ps = _ps.lerp(pl.global_position, 0.22)
		_suena()
		_lentas_vive()
		if run.gente != null:                           # nadie se le cruza al atleta, tampoco en el ensayo (si no, la toma no sale igual)
			for a2: Dictionary in run.gente.L.duplicate():
				if (a2.p as Vector3).distance_to(pl.global_position) < 3.0:
					run.gente._quita(a2)
		if tt > _graba_fin:
			break
		if k % 30 == 1:
			for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
				(cl as CanvasLayer).visible = false
			for lb in get_tree().root.find_children("*", "Label3D", true, false):      # rótulos del mapa: en cine parecen letreros flotando
				(lb as Label3D).visible = false
			if run.vida != null and is_instance_valid(run.vida._hojas):                # hojas al viento: pegadas a la lente son triángulos amarillos
				run.vida._hojas.visible = false
		tt += 1.0 / 60.0
		if not _ensayo and not _formas.is_empty():
			for fo: Array in _formas:
				if not bool(fo[2]) and tt >= float(fo[0]):
					fo[2] = true
					if _forma == null:
						_forma = FormaPoder.pon(game)
					if int(fo[1]) == 0: _forma.apaga()
					elif int(fo[1]) == 3: _forma.domina()                # 3 = de base a dominado
					else: _forma.transforma(int(fo[1]))
					ev.append([snappedf(tt, 0.001), "rayo", 1])
		if _ensayo:
			_ruta.append(pl.global_position)
		if _mide and not _ensayo and tt >= _graba_ini and pl.state == S.AIR and pl.tricks.active:
			if pl.tricks.all_settled() and pl.time_to_ground() > 0.08:
				_postura += 1                              # mortal acabado y aún en el aire: el juego deja la postura genérica
		if _mide and not _ensayo and tt >= _graba_ini and pl.state == S.ROLL and Vector2(pl.velocity.x, pl.velocity.z).length() < 1.0:
			_rueda_quieta += 1                             # voltereta contra un muro: rueda en el sitio
		if _mide and not _ensayo and tt >= _graba_ini and k % 3 == 0:
			var vh := Vector2(pl.global_position.x - _mide_p.x, pl.global_position.z - _mide_p.z).length() * 20.0 if _mide_p != Vector3.ZERO else 0.0
			_mide_p = pl.global_position
			print("VEL %.2f %s v %.1f vy %.1f y %.2f clip %s" % [tt, S.keys()[pl.state], vh, pl.velocity.y, pl.global_position.y, str(pl.get("anim_name") if "anim_name" in pl else "")])
		if _fin:
			if resto < 0.0:
				resto = cola
			resto -= 1.0 / 60.0
			if resto <= 0.0:
				break
		if k % paso_f == 0 and not _ensayo and tt >= _graba_ini:
			var c: Array = _cam.call()
			var pos: Vector3 = _guarda(c[0], c[1]) if _guardar else c[0]
			ojo.look_at_from_position(pos, c[1], c[3] if c.size() > 3 else Vector3.UP)
			ojo.fov = c[2]
			if _mide:
				var hom := pl.global_position + Vector3.UP * 1.0
				var ve: Vector3 = ojo.global_transform.affine_inverse() * hom
				var med := tan(deg_to_rad(ojo.fov) * 0.5)
				if ve.z > -0.2 or absf(ve.y / -ve.z) > med * 0.92 or absf(ve.x / -ve.z) > med * 1.6 or not game.camera.rig.is_visible_in_tree():
					_fuera += 1
			if _mide:                                        # ¿la cámara va a tirones? cambio de velocidad entre fotogramas
				var vc := (pos - _mc_p) * 60.0
				var mir := (c[1] as Vector3 - pos).normalized()
				var wc := rad_to_deg(mir.angle_to(_mc_d)) * 60.0 if _mc_d != Vector3.ZERO else 0.0
				if _mc_n > 2:
					_mc_a = maxf(_mc_a, (vc - _mc_v).length())
					_mc_w = maxf(_mc_w, absf(wc - _mc_wa))
				_mc_p = pos; _mc_v = vc; _mc_d = mir; _mc_wa = wc; _mc_n += 1
			_despeja(pos, c[1])
			if n % cada == 0 and not seco:
				RenderingServer.render_loop_enabled = true      # sin GPU: solo se dibuja lo que se guarda (pide --fixed-fps 60)
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [out, n], 0.95)
				RenderingServer.render_loop_enabled = false
			n += 1

# ------------------------------------------------------------------ los planos

## Vista de dron del monumento: una vuelta corta y lenta, acercándose. Sin nadie.
func _aereo(trozo: String, r0: float, r1: float, sube: float, an0: float, giro: float, dura: float, corta := 0.0) -> void:
	var m: Dictionary = await _monumento(trozo)
	var centro: Vector3 = m.lugar
	var alto: float = m.alto
	_mobiliario(false)
	await f(60)
	_fin = false
	_guardar = false
	var t0 := tt
	_cam = func() -> Array:
		var u := clampf((tt - t0) / dura, 0.0, 1.0)
		var e := u * u * (3.0 - 2.0 * u)
		var an := an0 + giro * (0.35 * u + 0.65 * e)
		var radio := maxf(alto, 40.0) * lerpf(r0, r1, e)
		var cam := centro + Vector3(cos(an) * radio, alto * lerpf(sube + 0.25, sube, e) + 10.0, sin(an) * radio)
		return [cam, centro + Vector3.UP * alto * 0.52, lerpf(46.0, 40.0, e)]
	await rueda(tt + (corta if corta > 0.0 else dura))

func _estilo(como: String, sp: Dictionary, corre: bool) -> void:
	var rumbo: Vector3 = sp.rumbo
	var lado: Vector3 = -(sp.al as Vector3)
	var sitio: Vector3 = sp.sitio
	var t0 := tt
	var hueco: float = minf(float(sp.hueco) - 1.0, 9.0)
	match como:
		"lateral":
			_cam = func() -> Array:
				return [_ps + lado * minf(4.3, hueco) + Vector3.UP * 0.75 + rumbo * 0.9, _ps + Vector3.UP * 1.1 + rumbo * 0.7, 36.0]
		"bajo":
			var fijo := sitio + rumbo * (11.5 if corre else 8.2) + lado * 1.3 + Vector3.UP * 0.5
			_cam = func() -> Array:
				return [fijo, pl.global_position + Vector3.UP * 1.25, 46.0 if corre else 52.0]
		"trasera":
			_cam = func() -> Array:
				return [_ps - rumbo * 3.1 + lado * 1.0 + Vector3.UP * 1.0, _ps + rumbo * 2.0 + Vector3.UP * 1.25, 46.0]
		"orbita":
			_cam = func() -> Array:
				var an := 0.5 + (tt - t0) * 0.55
				return [_ps + (lado * cos(an) + rumbo * sin(an)) * minf(3.9, hueco) + Vector3.UP * (0.8 + 0.25 * sin(an)), _ps + Vector3.UP * 1.1, 40.0]
		"heroica":
			# baja y pegada, por delante: el atleta crece en cuadro con el monumento detrás
			_cam = func() -> Array:
				return [_ps + lado * minf(3.1, hueco) + rumbo * 2.2 + Vector3.UP * 0.28, _ps + Vector3.UP * 1.25 - lado * 2.0, 52.0]
		"frente":
			# espera en el suelo y él viene de frente: el truco le pasa por encima
			var espera := sitio + rumbo * 13.5 + lado * 0.9 + Vector3.UP * 0.25
			_cam = func() -> Array:
				return [espera, pl.global_position + Vector3.UP * 1.3, 50.0]
		"vuelta":
			# travelling que lo adelanta girando a su alrededor mientras corre y gira
			_cam = func() -> Array:
				var an := -0.9 + (tt - t0) * 0.7
				return [_ps + (lado * cos(an) + rumbo * sin(an)) * minf(3.4, hueco) + Vector3.UP * (0.45 + 0.35 * sin(an * 0.7 + 1.0)), _ps + Vector3.UP * 1.2, 46.0]
		"grua", "lenta":
			_cam = func() -> Array:
				var u := clampf((tt - t0) / 3.2, 0.0, 1.0)
				var e := u * u * (3.0 - 2.0 * u)
				return [_ps + lado * minf(lerpf(3.6, 5.6, e), hueco) + rumbo * lerpf(2.4, 0.6, e) + Vector3.UP * lerpf(0.4, 1.9, e), _ps + Vector3.UP * lerpf(1.15, 1.4, e), lerpf(38.0, 44.0, e)]

func _prepara_truco(trozo: String, carrera: float, corre: bool) -> Dictionary:
	var m: Dictionary = await _monumento(trozo)
	_mobiliario(false)
	var sp: Dictionary = _explanada(m, carrera)
	if sp.is_empty():
		print("SIN EXPLANADA")
		get_tree().quit(1)
		return {}
	var rumbo: Vector3 = sp.rumbo
	_pon_sol(sp.sitio, rumbo, carrera, -(sp.al as Vector3))
	await _ve_a((sp.sitio as Vector3) - rumbo * (0.0 if corre else -5.0), 90, rumbo)
	return sp

## Un truco de gesto (SALTO + deslizar), parado o con carrera
func _truco(trozo: String, nombre: String, gestos: Array, corre: bool, cam: String) -> void:
	var sp: Dictionary = await _prepara_truco(trozo, 20.0 if corre else 12.0, corre)
	if sp.is_empty():
		return
	Settings.parkour_auto = false
	_estilo(cam, sp, corre)
	_fin = false
	var piloto := func() -> void:
		await f(18)
		if corre:
			joystick(true)
			for k in 110:
				await f(1)
				if k > 45 and pl.speed() > 6.4:
					break
		if cam == "lenta":                              # el único momento a cámara lenta: el más difícil
			_lenta(0.30, 1.2, 8 + 10 * gestos.size())
		await gesto(gestos)
		joystick(true)                                  # cae y sigue corriendo: el plano se corta en marcha
		await f(50)
		_fin = true
		await f(30)
		joystick(false)
	piloto.call()
	await rueda(tt + 9.0, 0.3)
	print("PLANO ", nombre, " → ", hechos, " ", "BIEN" if str(hechos).contains(nombre) else "MAL")

# ------------------------------------------------------------------ EL DIRECTOR: una toma continua, la cámara cambia de sitio sin cortar

var hitos: Array = []                   # [segundo, "s" despega | "c" pisa] de esta pasada
var _vuela := false
var _ensayo := false                    # pasada sin cámara ni fotogramas: solo para saber cuándo pasa cada cosa
var _graba_ini := 0.0
var _graba_fin := 1.0e9
var _y_salto := 0.0
var _golpe_t := -9.0
var _golpe_f := 0.0
var _lentas: Array = []                 # [hito, fotogramas después, cuánto, fotogramas que dura, hecho]
var _lenta_k := 0
var _lenta_a := 1.0
var _d_claves: Array = []
var _d_rumbo := Vector3.FORWARD
var _d_lado := Vector3.RIGHT
var _d_sitio := Vector3.ZERO
var _d_y := 0.0
var _pm := Vector3.ZERO

## "s2-0.4" = 0,4 s antes del segundo despegue · "c1+0.2" = 0,2 s después de la primera recepción · "fin-0.5" · o segundos
func _cuando(spec: Variant, hs: Array, fin: float) -> float:
	if spec is float or spec is int:
		return float(spec)
	var s := String(spec)
	var base := fin
	var resto := ""
	if s.begins_with("fin"):
		resto = s.substr(3)
	else:
		var i := 1
		while i < s.length() and s[i].is_valid_int():
			i += 1
		var k := int(s.substr(1, i - 1))
		resto = s.substr(i)
		var c := 0
		for h: Array in hs:
			if String(h[1]) == s.substr(0, 1):
				c += 1
				if c == k:
					base = float(h[0])
					break
	return base + (float(resto) if resto != "" else 0.0)

## La cámara lenta entra y sale poco a poco, y se dispara sola tantos fotogramas después de un despegue o una recepción
func _lentas_vive() -> void:
	for l: Array in _lentas:
		if not bool(l[4]) and tt >= _cuando(String(l[0]), hitos, 1.0e9) + float(l[1]) / 60.0:
			l[4] = true
			_lenta_k = int(l[3])
			_lenta_a = float(l[2])
			ev.append([snappedf(tt, 0.001), "silencio_ini", 0])
	if _lenta_k > 0:
		_lenta_k -= 1
		Engine.time_scale = move_toward(Engine.time_scale, _lenta_a, 0.09)
		if _lenta_k == 0:
			ev.append([snappedf(tt, 0.001), "silencio_fin", 0])
	elif Engine.time_scale < 1.0:
		Engine.time_scale = move_toward(Engine.time_scale, 1.0, 0.07)

func _herm(cs: Array, i: int, k: String, def: float, u: float) -> float:
	var a: Dictionary = cs[i]
	var b: Dictionary = cs[mini(i + 1, cs.size() - 1)]
	var v0 := float(a.get(k, def))
	var v1 := float(b.get(k, def))
	var dt := maxf(float(b._t) - float(a._t), 0.001)
	var m0 := (v1 - v0) / dt
	var m1 := m0
	if i > 0:
		var z: Dictionary = cs[i - 1]
		m0 = (v1 - float(z.get(k, def))) / maxf(float(b._t) - float(z._t), 0.001)
	if i + 2 < cs.size():
		var y: Dictionary = cs[i + 2]
		m1 = (float(y.get(k, def)) - v0) / maxf(float(y._t) - float(a._t), 0.001)
	var u2 := u * u
	var u3 := u2 * u
	return (2.0 * u3 - 3.0 * u2 + 1.0) * v0 + (u3 - 2.0 * u2 + u) * dt * m0 + (-2.0 * u3 + 3.0 * u2) * v1 + (u3 - u2) * dt * m1

# ------------------------------------------------------------------ LA CÁMARA SE CALCULA ENTERA ANTES DE RODAR
## En el ensayo se apunta por dónde pasa el atleta fotograma a fotograma. Con eso se traza el camino de la cámara de toda la toma,
## se aparta de lo que tenga delante y se alisa mirando hacia delante y hacia atrás: no va con retraso ni frena cuando él pisa.
var _ruta: PackedVector3Array = []
var _plan_p: PackedVector3Array = []
var _plan_m: PackedVector3Array = []
var _plan_f: PackedFloat32Array = []

func _alisa(v: PackedVector3Array, sigma: float) -> PackedVector3Array:
	var r := int(ceil(sigma * 2.6))
	var w: PackedFloat32Array = []
	for j in range(-r, r + 1):
		w.append(exp(-0.5 * (j / sigma) * (j / sigma)))
	var o: PackedVector3Array = []
	o.resize(v.size())
	for i in v.size():
		var a := Vector3.ZERO
		var q := 0.0
		for j in range(-r, r + 1):
			var k := i + j
			var x: Vector3
			if k < 0:
				x = v[0] * 2.0 - v[mini(-k, v.size() - 1)]                    # se prolonga con la misma velocidad
			elif k >= v.size():
				x = v[-1] * 2.0 - v[maxi(2 * v.size() - 2 - k, 0)]
			else:
				x = v[k]
			a += x * w[j + r]
			q += w[j + r]
		o[i] = a / q
	return o

func _traza(op: Dictionary) -> void:
	_plan_p.clear(); _plan_m.clear(); _plan_f.clear()
	if _ruta.size() < 20:
		return
	var suave := _alisa(_ruta, 9.0)
	var tope := _ruta.size()
	var pos: PackedVector3Array = []
	var mir: PackedVector3Array = []
	var guarda_tt := tt
	var tapados := 0
	var ini := maxi(int(_graba_ini * 60.0) - 20, 0)
	var fin := mini(int(_graba_fin * 60.0) + 20, tope)
	for k in tope:
		tt = k / 60.0
		var q := _geom(suave[k])
		var p: Vector3 = q[0]
		if k >= ini and k < fin:
			var yo := _ruta[k] + Vector3.UP * 1.0
			var b := _rayo(Vector3(p.x, maxf(p.y, yo.y) + 2.5, p.z), Vector3(p.x, p.y - 0.6, p.z))
			if not b.is_empty():
				p.y = maxf(p.y, (b.position as Vector3).y + 0.25)
			if not _ve(p, yo):                                # algo en medio: se acerca lo justo para verlo
				var libre := 0.0
				for s in range(9, 3, -1):
					if _ve(yo.lerp(p, s / 10.0), yo):
						libre = s / 10.0
						break
				if libre > 0.0:
					p = yo.lerp(p, maxf(libre - 0.08, 0.3))
				else:
					tapados += 1
		pos.append(p)
		mir.append(q[1])
		_plan_f.append(q[2])
	tt = guarda_tt
	_plan_p = _alisa(pos, float(op.get("suave", 8.0)))
	_plan_m = _alisa(mir, 5.0)
	var malos := 0
	for k in range(maxi(int(_graba_ini * 60.0), 0), mini(int(_graba_fin * 60.0), tope)):
		if not _ve(_plan_p[k], _ruta[k] + Vector3.UP * 1.0):
			malos += 1
	print("PLAN ", _plan_p.size(), " fotogramas · tapados ", malos)

func _del_plan() -> Array:
	var k := clampi(int(round(tt * 60.0)), 0, _plan_p.size() - 1)
	return [_plan_p[k], _plan_m[k], _plan_f[k]]

## La geometría de las claves para un instante, con el atleta en `yo` (ya alisado)
func _geom(yo: Vector3) -> Array:
	var cs := _d_claves
	var i := 0
	while i < cs.size() - 2 and tt > float(cs[i + 1]._t):
		i += 1
	var a: Dictionary = cs[i]
	var b: Dictionary = cs[mini(i + 1, cs.size() - 1)]
	var u := clampf((tt - float(a._t)) / maxf(float(b._t) - float(a._t), 0.001), 0.0, 1.0)
	var base := Vector3(yo.x, lerpf(_d_sitio.y, yo.y, _herm(cs, i, "sy", 0.35, u)), yo.z)
	var mira := yo + Vector3.UP * _herm(cs, i, "mh", 1.15, u) + _d_rumbo * _herm(cs, i, "ad", 0.4, u) + _d_lado * _herm(cs, i, "la", 0.0, u)
	var fov := _herm(cs, i, "fov", 42.0, u)
	var pos := Vector3.ZERO
	if a.has("fija") or b.has("fija"):
		pos = _pos_clave(a, base).lerp(_pos_clave(b, base), u * u * u * (u * (u * 6.0 - 15.0) + 10.0))
	else:
		var az := deg_to_rad(_herm(cs, i, "az", 90.0, u))
		pos = base + (_d_rumbo * cos(az) + _d_lado * sin(az)) * _herm(cs, i, "d", 4.0, u) + Vector3.UP * _herm(cs, i, "h", 0.8, u)
	var zoom := _herm(cs, i, "zoom", 0.0, u)
	if zoom > 0.0:
		fov = clampf(rad_to_deg(2.0 * atan(zoom * 0.5 / maxf(pos.distance_to(mira), 0.5))), 7.0, 75.0)
	return [pos, mira, fov]

## Primera persona: la cámara de acción del propio juego (Replay._pov), filtrada para que no tiemble con cada zancada
var _pov_q := Quaternion.IDENTITY
var _pov_p := Vector3.ZERO
func _subjetiva() -> Array:
	if _pov_cam == null:
		_pov_cam = Camera3D.new()
		add_child(_pov_cam)
	Replay._pov(_pov_cam, game.camera.rig)
	var g := _pov_cam.global_transform
	var rel := g.origin - pl.global_position + pl.velocity / 60.0       # el cuerpo se dibuja un fotograma más tarde: se adelanta lo que va a correr
	var q := g.basis.get_rotation_quaternion()
	if _pov_q == Quaternion.IDENTITY:
		_pov_q = q
		_pov_p = rel
	_pov_q = _pov_q.slerp(q, 0.3)
	_pov_p = rel
	ojo.near = 0.1                                   # por delante de la cara y el pelo; las manos quedan más lejos
	var b := Basis(_pov_q)
	return [pl.global_position + _pov_p - b.z * 0.15, pl.global_position + _pov_p - b.z * 4.0, 88.0, b.y]
var _pov_cam: Camera3D = null

## Cada clave: {t, az (grados: 0 delante · 90 del lado libre, con el monumento detrás · 180 detrás), d, h, mh, ad, la, fov, sy}
##             o {t, fija: [adelante, al lado, alto], mh, fov}: la cámara espera clavada en ese punto de la calle
func _dirige() -> Array:
	var cs := _d_claves
	var i := 0
	while i < cs.size() - 2 and tt > float(cs[i + 1]._t):
		i += 1
	var a: Dictionary = cs[i]
	var b: Dictionary = cs[mini(i + 1, cs.size() - 1)]
	var u := clampf((tt - float(a._t)) / maxf(float(b._t) - float(a._t), 0.001), 0.0, 1.0)
	var sy := _herm(cs, i, "sy", 0.35, u)
	_d_y = lerpf(_d_y, pl.global_position.y, 0.10 + 0.45 * clampf(absf(pl.velocity.y) / 22.0, 0.0, 1.0))      # cayendo deprisa la cámara baja pegada a él
	var base := Vector3(_ps.x, lerpf(_d_sitio.y, _d_y, sy), _ps.z)
	_pm = _pm.lerp(pl.global_position, 0.45)
	var mira := (Vector3(_ps.x, lerpf(_d_y, _ps.y, 0.6), _ps.z) if not (a.has("fija") or b.has("fija")) else _pm) + Vector3.UP * _herm(cs, i, "mh", 1.15, u) + _d_rumbo * _herm(cs, i, "ad", 0.4, u) + _d_lado * _herm(cs, i, "la", 0.0, u)
	var fov := _herm(cs, i, "fov", 42.0, u)
	var pos := Vector3.ZERO
	if a.has("fija") or b.has("fija"):
		var e := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
		pos = _pos_clave(a, base).lerp(_pos_clave(b, base), e)
	else:
		var az := deg_to_rad(_herm(cs, i, "az", 90.0, u))
		pos = base + (_d_rumbo * cos(az) + _d_lado * sin(az)) * _herm(cs, i, "d", 4.0, u) + Vector3.UP * _herm(cs, i, "h", 0.8, u)
	var zoom := _herm(cs, i, "zoom", 0.0, u)             # teleobjetivo que sigue: el atleta ocupa siempre lo mismo
	if zoom > 0.0:
		fov = clampf(rad_to_deg(2.0 * atan(zoom * 0.5 / maxf(pos.distance_to(mira), 0.5))), 7.0, 75.0)
	var bajo := _rayo(Vector3(pos.x, maxf(pos.y, pl.global_position.y) + 2.5, pos.z), Vector3(pos.x, pos.y - 1.0, pos.z))
	if not bajo.is_empty():
		pos.y = maxf(pos.y, (bajo.position as Vector3).y + 0.22)      # nunca por debajo del suelo ni metida en un tejado
	# pulso de cámara al hombro, muy leve, y sacudida corta cuando cae de alto
	var dist := pos.distance_to(mira)
	mira += (ojo.global_transform.basis.x * (sin(tt * 5.3) + 0.6 * sin(tt * 8.9 + 1.0)) + Vector3.UP * (sin(tt * 6.1 + 2.0) + 0.6 * sin(tt * 9.7))) * 0.0035 * dist
	var g := tt - _golpe_t
	if g < 0.45:
		mira += Vector3.UP * sin(g * 55.0) * exp(-g * 9.0) * 0.05 * _golpe_f * dist * 0.25
	return [pos, mira, fov]

func _pos_clave(c: Dictionary, base: Vector3) -> Vector3:
	if c.has("fija"):
		var fj: Array = c.fija
		return _d_sitio + _d_rumbo * float(fj[0]) + _d_lado * float(fj[1]) + Vector3.UP * float(fj[2])
	var az := deg_to_rad(float(c.get("az", 90.0)))
	return base + (_d_rumbo * cos(az) + _d_lado * sin(az)) * float(c.get("d", 4.0)) + Vector3.UP * float(c.get("h", 0.8))

## El piloto de una toma: una lista de actos, uno tras otro, sin soltar la carrera
##   ["corre", fotogramas] · ["gesto", [toques]] · ["acro", "cadena:roundoff,bhs,flip_back"] · ["salta"] · ["anda", fotogramas]
var _trote := 0.0
func _actua(actos: Array) -> void:
	_trote = 0.0
	for ac: Array in actos:
		match String(ac[0]):
			"corre":
				joystick(true)
				await f(int(ac[1]))
			"veloz":                                   # corre hasta ir lanzado
				joystick(true)
				for k in 140:
					await f(1)
					if k > 30 and pl.speed() > float(ac[1]):
						break
			"trota":                                   # carrera suave de tricking: el mortal casi no le quita velocidad, no se ve frenazo
				m_move = Vector2(0, float(ac[2]) if ac.size() > 2 else 0.62)
				m_sprint = false
				_trote = m_move.y
				await f(int(ac[1]))
			"enlaza":                                  # cae y sale otra vez en el mismo bote, sin correr entre medias
				for g: Array in ac[1]:
					await gesto(g)
					await f(int(ac[2]) if ac.size() > 2 else 1)
				if _trote > 0.0:
					m_move = Vector2(0, _trote)
			"anda":
				m_move = Vector2(0, 0.45)
				m_sprint = false
				await f(int(ac[1]))
			"gesto":
				await gesto(ac[1])
				if _trote > 0.0:
					m_move = Vector2(0, _trote)
				else:
					joystick(true)
			"salta":
				m_jump = true
				await tierra()
			"acro":
				joystick(false)
				acro.rumbo = _d_rumbo
				acro.haz([String(ac[1])])
				await f(2)
				while not acro.libre():
					await f(1)
				pl.camera_yaw = atan2(-_d_rumbo.x, -_d_rumbo.z)
				joystick(true)
	_fin = true

## TOMA CONTINUA: se ensaya una vez sin cámara (para saber cuándo despega y cuándo pisa) y se rueda igual con la cámara
## ya colocada para cada momento. op: desde, hasta (qué trozo se guarda), lentas, espera (nombres), sebas
func _rueda_toma(sitio: Vector3, rumbo: Vector3, lado: Vector3, lanza: Callable, claves: Array, op: Dictionary) -> void:
	_d_rumbo = rumbo
	_d_lado = lado
	_d_sitio = sitio
	var h0: Array = []
	var fin0 := 0.0
	for pasada in 2:
		_ensayo = pasada == 0
		if _ensayo:
			_ruta.clear()
		_rec = {}
		joystick(false)
		_combinado = null                                # el piloto de la pasada anterior seguía trotando mientras se colocaba
		for intento in 6:                                # recién llegado al barrio el juego aún lo recoloca: hasta que se quede en su marca
			await _ve_a(sitio - Vector3.UP * float(op.get("baja", 0.0)), int(op.get("reposo", 70)), rumbo)
			if Vector2(pl.global_position.x - sitio.x, pl.global_position.z - sitio.z).length() < 0.6 and pl.state == S.GROUND:
				break
			await f(90)
		joystick(false)
		if bool(op.get("limpia", false)):                 # sin racha ni «flow» de la pasada anterior: corre igual en las dos
			game.combo.reset_all()
			game.flow.reset()
		hitos = []
		hechos = []
		ev = []
		tt = 0.0
		_fin = false
		_vuela = false
		_golpe_t = -9.0
		_corr = Vector3.ZERO
		_tapado = 0
		_d_y = pl.global_position.y
		_pm = pl.global_position
		_guardar = bool(op.get("guarda", true))
		_lentas = []
		for l: Array in op.get("lentas", []):
			_lentas.append([l[0], l[1], l[2], l[3], false])
		_graba_ini = 0.0
		_graba_fin = 1.0e9
		if not _ensayo:
			_d_claves = []
			for c: Dictionary in claves:
				var c2 := c.duplicate()
				c2["_t"] = _cuando(c.t, h0, fin0)
				_d_claves.append(c2)
			_d_claves.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x._t) < float(y._t))
			_formas = []
			for fo: Array in op.get("formas", []):
				_formas.append([_cuando(fo[0], h0, fin0), fo[1], false])
			_graba_ini = _cuando(op.get("desde", 0.0), h0, fin0)
			_graba_fin = _cuando(op.get("hasta", "fin"), h0, fin0)
			if bool(op.get("pov", false)):
				_cam = _subjetiva
			elif bool(op.get("trazada", false)):
				_traza(op)
				_cam = _del_plan if _plan_p.size() > 0 else _dirige
				_guardar = false
			else:
				_cam = _dirige
			_pov_q = Quaternion.IDENTITY
			print("HITOS ensayo ", h0, " fin ", snappedf(fin0, 0.01), " · graba ", snappedf(_graba_ini, 0.01), "–", snappedf(_graba_fin, 0.01))
		lanza.call()
		await rueda(60.0, 0.0)
		Engine.time_scale = 1.0
		if _ensayo:
			h0 = hitos.duplicate(true)
			fin0 = tt
			print("ENSAYO → ", hechos)
			if hechos.is_empty() and (op.has("combo") or not (op.get("espera", []) as Array).is_empty()):      # recién llegado al barrio aún no obedecía: se ensaya otra vez
				_fin = false
				await _ve_a(sitio - Vector3.UP * float(op.get("baja", 0.0)), 120, rumbo)
				hitos = []
				_ruta.clear()
				tt = 0.0
				lanza.call()
				await rueda(60.0, 0.0)
				h0 = hitos.duplicate(true)
				fin0 = tt
				print("ENSAYO (2) → ", hechos)
	_rec = {}
	if _mide:
		print("CAMARA salto de velocidad ", snappedf(_mc_a, 0.01), " m/s · salto de giro ", snappedf(_mc_w, 0.1), " grados/s · POSTURA genérica ", _postura, " fotogramas · voltereta parada ", _rueda_quieta, " · FUERA de cuadro ", _fuera)
	# lo que suena, contado desde el primer fotograma guardado
	var ev2: Array = []
	for e: Array in ev:
		if float(e[0]) >= _graba_ini and float(e[0]) <= _graba_fin:
			ev2.append([snappedf(float(e[0]) - _graba_ini, 0.001), e[1], e[2]])
	ev = ev2
	var ok := true
	for nombre: String in op.get("espera", []):
		if not str(hechos).contains(nombre):
			ok = false
	print("PLANO toma → ", hechos, " ", "BIEN" if ok and _caidas == 0 else "MAL", "" if hitos.size() == h0.size() else " (¡la toma no ha salido igual que el ensayo!)", " caídas ", _caidas)

## Toma continua junto a un monumento, en una recta llana: varios trucos seguidos sin dejar de correr
func _toma(trozo: String, carrera: float, actos: Array, claves: Array, op: Dictionary) -> void:
	if bool(op.get("sebas", false)):
		await _trae_sebas()
	var sp: Dictionary
	if op.has("sitio"):                                # marca puesta a mano: [x, z] y hacia dónde corre; `al` = lado contrario a la cámara
		var q: Array = op.sitio
		var ru := Vector3(float(q[2]), 0, float(q[3])).normalized()
		await _ve_a(_suelo(Vector3(float(q[0]), 0, float(q[1]))), 240, ru)
		_mobiliario(false)
		sp = {"sitio": _suelo(Vector3(float(q[0]), 0, float(q[1]))), "rumbo": ru, "al": -ru.cross(Vector3.UP) * float(op.get("lado", 1.0))}
		_pon_sol(sp.sitio, ru, carrera, -(sp.al as Vector3))
		if op.has("sol"):
			var sv: Array = op.sol
			SOL = (ru * float(sv[0]) - (sp.al as Vector3) * float(sv[1]) + Vector3.UP * float(sv[2])).normalized()
			(game.sun as DirectionalLight3D).basis = Basis.looking_at(-SOL)
		print("MARCA ", sp, " recta libre ", _libre(sp.sitio + Vector3.UP, ru, 60.0))
	else:
		sp = await _prepara_truco(trozo, carrera, true)
	if sp.is_empty():
		return
	Settings.parkour_auto = false
	await _rueda_toma(sp.sitio, sp.rumbo, -(sp.al as Vector3), func() -> void: _actua(actos), claves, op)

## Líneas de freerunning de las de verdad: uno o dos trucos con su carrera, nada de encadenar giros sin parar
const LINEAS := {
	"gainer_sola": [["gesto", [Vector2(0, -1)]], ["corre", 60]],
	"cork720_sola": [["gesto", [Vector2(0.7, -0.7), Vector2(1, 0)]], ["corre", 60]],
	"webster_gainer": [["gesto", [Vector2(0, 1)]], ["corre", 30], ["gesto", [Vector2(0, -1)]], ["corre", 60]],
	"gainer_cork": [["gesto", [Vector2(0, -1)]], ["corre", 30], ["gesto", [Vector2(0.7, -0.7)]], ["corre", 60]],
	"cork_piru": [["gesto", [Vector2(0.7, -0.7)]], ["corre", 30], ["gesto", [Vector2(0, -1), Vector2.ZERO]], ["corre", 60]],
	"cheat_side": [["gesto", [Vector2(0, -1), Vector2(1, 0)]], ["corre", 30], ["gesto", [Vector2(-1, 0)]], ["corre", 60]],
	"side_cork": [["gesto", [Vector2(-1, 0)]], ["corre", 30], ["gesto", [Vector2(0.7, -0.7)]], ["corre", 60]],
	"frontfull_gainer": [["gesto", [Vector2(0.7, 0.7)]], ["corre", 30], ["gesto", [Vector2(0, -1)]], ["corre", 60]],
	# COHERENTES CON LA INERCIA: corriendo hacia delante solo se gira hacia delante o de lado; hacia atrás, siempre tras una rondada
	"ad_ad": [["trota", 66, 0.75], ["enlaza", [[Vector2(0, 1)], [Vector2(0, 1)]]], ["trota", 40, 0.75]],
	"ad_lado": [["trota", 66, 0.75], ["enlaza", [[Vector2(0, 1)], [Vector2(-1, 0)]]], ["trota", 40, 0.75]],
	"ad_giro": [["trota", 66, 0.75], ["enlaza", [[Vector2(0, 1)], [Vector2(0.7, 0.7)]]], ["trota", 40, 0.75]],
	"ro_plancha": [["veloz", 6.0], ["acro", "cadena:roundoff,flip_back"], ["corre", 40]],
	"ro_tirabuzon": [["veloz", 6.0], ["acro", "cadena:roundoff,full_back"], ["corre", 40]],
	"ro_ff_doble": [["veloz", 6.0], ["acro", "cadena:roundoff,bhs,double_back"], ["corre", 40]],
	"ro_ff_tirabuzon": [["veloz", 6.0], ["acro", "cadena:roundoff,bhs,full_back"], ["corre", 40]],
	"tumbling": [["acro", "cadena:roundoff,bhs,flip_back"], ["corre", 60]],
}
## Cámaras tranquilas, de las que graban freerunning: cuerpo entero siempre en cuadro, pocos grados de vuelta y sin tirones
const OJOS := {
	"lateral": [{"t": 0.0, "az": 78.0, "d": 4.6, "h": 0.55, "mh": 1.15, "fov": 40.0}, {"t": "s1", "az": 82.0, "d": 4.3, "h": 0.45, "mh": 1.3, "fov": 40.0},
		{"t": "c1", "az": 90.0, "d": 4.3, "h": 0.5, "mh": 1.2, "fov": 40.0}, {"t": "fin", "az": 104.0, "d": 4.8, "h": 0.6, "mh": 1.2, "fov": 40.0}],
	"cruza": [{"t": 0.0, "az": 36.0, "d": 5.6, "h": 0.4, "mh": 1.15, "fov": 40.0}, {"t": "s1", "az": 48.0, "d": 4.7, "h": 0.35, "mh": 1.35, "fov": 40.0},
		{"t": "c1", "az": 62.0, "d": 4.4, "h": 0.4, "mh": 1.2, "fov": 40.0}, {"t": "fin", "az": 96.0, "d": 4.8, "h": 0.6, "mh": 1.2, "fov": 40.0}],
	"combo": [{"t": 0.0, "az": 62.0, "d": 5.4, "h": 0.45, "mh": 1.15, "fov": 42.0}, {"t": "c1", "az": 78.0, "d": 4.7, "h": 0.4, "mh": 1.3, "fov": 42.0},
		{"t": "fin-0.7", "az": 98.0, "d": 4.5, "h": 0.45, "mh": 1.25, "fov": 42.0}, {"t": "fin", "az": 108.0, "d": 4.8, "h": 0.5, "mh": 1.2, "fov": 42.0}],
	"forma": [{"t": 0.0, "az": 34.0, "d": 4.0, "h": 0.3, "mh": 1.25, "fov": 42.0}, {"t": "s1+0.3", "az": 50.0, "d": 3.5, "h": 0.4, "mh": 1.35, "fov": 42.0},
		{"t": "fin-0.8", "az": 84.0, "d": 3.7, "h": 0.5, "mh": 1.2, "fov": 42.0}, {"t": "fin", "az": 96.0, "d": 3.9, "h": 0.6, "mh": 1.2, "fov": 42.0}],
	"heroica": [{"t": 0.0, "az": 24.0, "d": 4.4, "h": 0.16, "mh": 1.25, "fov": 52.0}, {"t": "c1", "az": 40.0, "d": 3.4, "h": 0.16, "mh": 1.45, "fov": 52.0},
		{"t": "fin", "az": 72.0, "d": 3.4, "h": 0.3, "mh": 1.3, "fov": 50.0}],
	"lejana": [{"t": 0.0, "az": 74.0, "d": 12.0, "h": 1.0, "mh": 1.1, "zoom": 4.6}, {"t": "c1", "az": 82.0, "d": 11.0, "h": 0.9, "mh": 1.2, "zoom": 4.0}, {"t": "fin", "az": 92.0, "d": 10.0, "h": 0.8, "mh": 1.2, "zoom": 3.8}],
	"detras": [{"t": 0.0, "az": 168.0, "d": 3.4, "h": 0.9, "mh": 1.3, "fov": 58.0}, {"t": "c1", "az": 150.0, "d": 3.6, "h": 0.5, "mh": 1.35, "fov": 56.0}, {"t": "fin", "az": 122.0, "d": 3.8, "h": 0.4, "mh": 1.3, "fov": 52.0}],
	"grua": [{"t": 0.0, "az": 50.0, "d": 4.2, "h": 0.25, "mh": 1.25, "fov": 48.0}, {"t": "c1", "az": 66.0, "d": 4.6, "h": 0.9, "mh": 1.2, "fov": 48.0}, {"t": "fin", "az": 96.0, "d": 6.0, "h": 2.8, "mh": 1.0, "fov": 46.0}],
	"combo2": [{"t": 0.0, "az": 30.0, "d": 6.2, "h": 0.5, "mh": 1.15, "fov": 42.0}, {"t": "c1", "az": 46.0, "d": 5.2, "h": 0.4, "mh": 1.3, "fov": 42.0},
		{"t": "fin-0.7", "az": 74.0, "d": 4.6, "h": 0.45, "mh": 1.25, "fov": 42.0}, {"t": "fin", "az": 88.0, "d": 4.8, "h": 0.5, "mh": 1.2, "fov": 42.0}],
	"combo3": [{"t": 0.0, "az": 128.0, "d": 5.0, "h": 0.5, "mh": 1.2, "fov": 44.0}, {"t": "c1", "az": 112.0, "d": 4.6, "h": 0.4, "mh": 1.3, "fov": 43.0},
		{"t": "fin-0.7", "az": 84.0, "d": 4.5, "h": 0.45, "mh": 1.25, "fov": 42.0}, {"t": "fin", "az": 72.0, "d": 5.0, "h": 0.5, "mh": 1.2, "fov": 42.0}],
	"espalda": [{"t": 0.0, "az": 152.0, "d": 4.8, "h": 0.5, "mh": 1.3, "fov": 46.0}, {"t": "s1", "az": 158.0, "d": 4.6, "h": 0.35, "mh": 1.5, "fov": 46.0},
		{"t": "c1", "az": 160.0, "d": 4.8, "h": 0.4, "mh": 1.4, "fov": 46.0}, {"t": "fin", "az": 150.0, "d": 5.4, "h": 0.6, "mh": 1.4, "fov": 46.0}],
	"tumbling": [{"t": 0.0, "az": 70.0, "d": 5.2, "h": 0.5, "mh": 1.1, "fov": 40.0}, {"t": "fin-1.4", "az": 84.0, "d": 4.8, "h": 0.4, "mh": 1.3, "fov": 40.0},
		{"t": "fin", "az": 96.0, "d": 5.2, "h": 0.5, "mh": 1.2, "fov": 40.0}],
}
func _calle(trozo: String, linea: String, camara: String, op: Dictionary) -> void:
	var actos: Array = [] if String(LINEAS[linea][0][0]) == "trota" else [["veloz", 6.4]]
	actos.append_array(LINEAS[linea])
	var o := {"desde": "s1-0.9", "hasta": "fin-0.05", "limpia": true, "trazada": true}
	if linea.begins_with("ro_"):
		o["desde"] = "s1-1.9"                          # desde la carrera: se ve la rondada que da sentido al mortal atrás
	if true:
		_sentido = 1.0                                 # todas avanzan hacia la derecha: al cortar de una a otra el movimiento sigue
	o.merge(op, true)
	await _toma(trozo, float(op.get("carrera", 38.0)), actos, OJOS[camara], o)

## Salto grande de los de verdad desde una azotea: uno o dos mortales ESTIRADOS que llenan el vuelo entero (medido: el agrupado
## acaba a media altura y luego cae de pie; el estirado va a 1–1,5 vueltas por segundo y termina justo para pisar)
func _salto(sitio: String, gestos: Array, estirado: bool, espera: int, camara: String, op: Dictionary) -> void:
	var claves: Array
	if camara == "trípode":                            # clavada en la plaza, de lado: se ve el edificio, el arco entero y dónde cae
		claves = [{"t": 0.0, "az": 80.0, "d": 13.0, "h": -1.5, "mh": 0.9, "zoom": 5.4, "sy": 1.0}, {"t": "s1+0.6", "az": 84.0, "d": 10.0, "h": -1.0, "mh": 0.9, "zoom": 4.4, "sy": 1.0},
			{"t": "c1", "az": 74.0, "d": 7.0, "h": 0.4, "mh": 0.9, "zoom": 4.0, "sy": 1.0}, {"t": "fin", "az": 60.0, "d": 6.0, "h": 0.7, "mh": 1.0, "zoom": 3.8, "sy": 1.0}]
	else:                                              # pegada a su altura, baja con él
		claves = [{"t": 0.0, "az": 66.0, "d": 6.0, "h": 0.2, "mh": 1.0, "fov": 40.0, "sy": 1.0}, {"t": "s1+0.6", "az": 78.0, "d": 5.4, "h": 0.0, "mh": 0.9, "fov": 40.0, "sy": 1.0},
			{"t": "c1", "az": 66.0, "d": 5.2, "h": 0.4, "mh": 0.9, "fov": 40.0, "sy": 1.0}, {"t": "fin", "az": 50.0, "d": 5.2, "h": 0.6, "mh": 1.0, "fov": 40.0, "sy": 1.0}]
	var o := {"desde": "s1-0.5", "hasta": "c1+1.1", "guarda": false, "trazada": true, "limpia": true, "espera": ["Safety Roll"], "suelto": [gestos, estirado, espera]}
	o.merge(op, true)
	if o.has("claves"):
		claves = o.claves
	await _gran("truco@" + sitio, claves, o)

## UN COMBO ENTERO EN UN SOLO PLANO (CombosReales): nunca se corta por dentro. marca = [x, z, rumbo x, rumbo z]
var _combinado: CombosReales = null
func _combo(id: String, marca: Array, camara: String, op: Dictionary) -> void:
	var ru := Vector3(float(marca[2]), 0, float(marca[3])).normalized()
	var de := Vector3(float(marca[0]), 0, float(marca[1]))
	await _ve_a(_suelo(de), 240, ru)
	_mobiliario(false)
	de = _suelo(de)
	var lado := ru.cross(Vector3.UP) * float(op.get("lado", 1.0))
	_pon_sol(de, ru, 14.0, lado)
	if op.has("sol"):                                  # [adelante, hacia la cámara, arriba]
		var sv: Array = op.sol
		SOL = (ru * float(sv[0]) + lado * float(sv[1]) + Vector3.UP * float(sv[2])).normalized()
		(game.sun as DirectionalLight3D).basis = Basis.looking_at(-SOL)
	Settings.parkour_auto = false
	Settings.trick_controls = 1
	var o := {"desde": "s1-0.8", "hasta": "fin-0.1", "limpia": true, "trazada": true, "combo": true}
	o.merge(op, true)
	var lanza := func() -> void:
		_combinado = CombosReales.new(pl, ru, CombosReales.LISTA[id])
		_combinado.lado = int(op.get("mano", 1))             # -1: el combo va por la izquierda
		var c := _combinado
		var vigila := func() -> void:
			while not c.fin:
				await f(1)
			_fin = true
		vigila.call()
	await _rueda_toma(de, ru, lado, lanza, OJOS[camara], o)
	_combinado = null

## Lo mismo, pero el combo empieza en una pared, una barra o un kong (CombosReales.DESDE) y sigue por el suelo sin cortar
func _arranca(id: String, camara: Variant, op: Dictionary) -> void:
	var r: Dictionary = CombosReales.base(id, run)
	var dir: Vector3 = (r.dir as Vector3).normalized()
	await _ve_a((r.pos as Vector3) - Vector3.UP * 0.3, 60, dir)
	_mobiliario(String(CombosReales.DESDE[id][0]) == "barra")
	Settings.parkour_auto = bool(r.auto)
	Settings.trick_controls = 1
	var lado := dir.cross(Vector3.UP).normalized() * float(op.get("lado", 1.0))
	_pon_sol(r.pos, dir, 12.0, lado)
	var o := {"desde": "s1-0.8", "hasta": "fin-0.1", "limpia": true, "trazada": true, "combo": true, "baja": 0.3, "reposo": 40}
	o.merge(op, true)
	var lanza := func() -> void:
		_combinado = CombosReales.new(pl, dir, CombosReales.DESDE[id][2])
		_combinado._base = CombosReales.base(id, run).mando
		_combinado._bmin = 130 if String(CombosReales.DESDE[id][0]) == "kong" else 0
		_combinado.lado = int(op.get("mano", 1))             # -1: el combo va por la izquierda
		var c := _combinado
		var vigila := func() -> void:
			while not c.fin:
				await f(1)
			_fin = true
		vigila.call()
	await _rueda_toma(r.pos, dir, lado, lanza, OJOS[camara] if camara is String else camara, o)
	_combinado = null

func _receta_de(nombre: String, op: Dictionary) -> Dictionary:
	if not op.has("suelto"):
		return RecetasBcn.receta(nombre, run, pl)
	var su: Array = op.suelto
	var r: Dictionary = RecetasBcn.truco_en(nombre.get_slice("@", 1), [], [])
	r["mando"] = _mando_suelto(r.mando, su[0], bool(su[1]), int(su[2]))
	return r

func _mando_suelto(base: Callable, gestos: Array, estirado: bool, espera: int) -> Callable:
	var e := {"a": -1}
	return func(i: InputIntent, fr: int, p: PlayerController) -> void:
		base.call(i, fr, p)
		i.flick = Vector2.ZERO
		if e.a < 0 and p.state == S.AIR and fr > 20: e.a = fr
		if e.a >= 0 and p.state == S.AIR:
			var k := fr - int(e.a) - 1 - espera
			if k >= 0 and k % 7 == 0 and k / 7 < gestos.size(): i.flick = (gestos[k / 7] as Vector2).normalized()
		i.tuck = not estirado and p.state == S.AIR and p.tricks.active and p.tricks.has_rotation() and not p.tricks.all_settled()

## El salto desde una torre, como se cae en el juego desde muy alto: en cuanto deja el borde se echa de pecho, VOLANDO
## (la caída libre del juego, que por sí sola tarda medio segundo en entrar); tras `espera` fotogramas volando hace el truco
## (un gesto cada 7 fotogramas), vuelve a la postura de vuelo y cerca del suelo el juego saca solo el mortal de entrada y cae como un héroe.
func _mando_torre(pos: Vector3, d: Vector3, gestos: Array, espera: int, estirado := false) -> Callable:
	var yaw := atan2(-d.x, -d.z)
	var e := {"cae": false, "act": -1, "suelo": false}
	return func(i: InputIntent, fr: int, p: PlayerController) -> void:
		RecetasBcn.limpia(i)
		p.camera_yaw = yaw
		e.cae = e.cae or p.global_position.y < pos.y - 1.2
		if p.state == S.AIR and fr > 20 and p.global_position.y < pos.y - 0.2 and not e.suelo:
			p.caida_libre = true                         # pasado el pretil, en cuanto empieza a bajar: en picado, sin quedarse de pie en el aire
		if not e.cae:
			i.move = Vector2(0, 1)
			i.sprint = true
			i.vault_pressed = fr % 30 == 20
			return
		if p.state == S.AIR and not e.suelo:
			p.caida_libre = true
		if e.act < 0 and p.caida_l.activa:
			e.act = fr
		if e.act >= 0 and p.state == S.AIR:
			var k := fr - int(e.act) - espera
			if k >= 0 and k % 7 == 0 and k / 7 < gestos.size():
				i.flick = gestos[k / 7]
			i.tuck = not estirado and p.tricks.active and p.tricks.has_rotation() and not p.tricks.all_settled()
		if p.state == S.SKILL or (e.act >= 0 and p.state == S.GROUND):
			e.suelo = true
			p.caida_libre = false
		if e.suelo and p.state == S.GROUND:
			i.move = Vector2(0, 1)
			i.sprint = true

## Salto grande desde una azotea SIN caer de pie: la carrera y el salto los pone la receta; en cuanto baja del borde va en la
## caída libre del juego (en picado), hace el truco desde esa postura, vuelve a ella si sobra altura y el juego lo recibe como un héroe.
func _mando_pecho(base: Callable, pos: Vector3, gestos: Array, espera: int) -> Callable:
	var e := {"act": -1, "suelo": false}
	return func(i: InputIntent, fr: int, p: PlayerController) -> void:
		base.call(i, fr, p)
		if e.suelo:
			return
		i.flick = Vector2.ZERO                           # los gestos se dan ya en postura de vuelo
		if p.state == S.AIR and p.global_position.y < pos.y - 0.6:
			p.caida_libre = true
		if e.act < 0 and p.caida_l.activa:
			e.act = fr
		if e.act >= 0 and p.state == S.AIR:
			var k := fr - int(e.act) - espera
			if k >= 0 and k % 7 == 0 and k / 7 < gestos.size():
				i.flick = gestos[k / 7]
			i.tuck = p.tricks.active and p.tricks.has_rotation() and not p.tricks.all_settled()
		if e.act >= 0 and p.state != S.AIR:
			e.suelo = true
			p.caida_libre = false

## Toma continua de una receta comprobada (RecetasBcn): salto grande desde una azotea, muro, barra…
## op.lado: +1 la cámara a la derecha de la marcha · -1 a la izquierda
func _gran(nombre: String, claves: Array, op: Dictionary) -> void:
	if bool(op.get("sebas", false)):
		await _trae_sebas()
	var r: Dictionary = _receta_de(nombre, op)
	Settings.parkour_auto = bool(r.auto)
	Settings.rotation_assist = int(r.asiste)
	for k: String in (r.get("ajustes", {}) as Dictionary):
		Settings.set(k, r.ajustes[k])
	var dir: Vector3 = (r.dir as Vector3).normalized()
	var lado := dir.cross(Vector3.UP).normalized() * float(op.get("lado", 1.0))
	await _ve_a((r.pos as Vector3) - Vector3.UP * 0.3, 40, dir)
	_mobiliario(bool(op.get("mobiliario", false)))       # las barras de las azoteas van en esa capa: en esos planos se deja
	if op.has("sol"):
		var sv: Array = op.sol                            # [de frente/espalda, de lado, alto] respecto a la marcha
		SOL = (dir * float(sv[0]) + lado * float(sv[1]) + Vector3.UP * float(sv[2])).normalized()
		(game.sun as DirectionalLight3D).basis = Basis.looking_at(-SOL)
	else:
		_pon_sol(r.pos, dir, 8.0, lado)
	var o2 := op.duplicate()
	o2["baja"] = 0.3
	o2["reposo"] = 40
	if not o2.has("espera"):
		o2["espera"] = (r.espera as Array).filter(func(e: String) -> bool: return not e.begins_with("~"))
	var lanza := func() -> void:
		_rec = _receta_de(nombre, op)        # una receta nueva en cada pasada: guarda por dónde va
		pl.caida_libre = false
		if op.has("vuelo"):
			_rec.mando = _mando_torre(r.pos, dir, op.vuelo[1], int(op.vuelo[0]), (op.vuelo as Array).size() > 2)
		elif op.has("pecho"):
			_rec.mando = _mando_pecho(_rec.mando, r.pos, RecetasBcn.TRUCOS[nombre.get_slice("@", 0)][0], int(op.pecho))
		_rec_f = 0
		var piloto := func() -> void:
			while not _rec.is_empty() and _rec_f < int(r.frames):
				await f(1)
			_fin = true
		piloto.call()
	await _rueda_toma(r.pos, dir, lado, lanza, claves, o2)

func _lenta(cuanto: float, dura: float, tras: int) -> void:
	await f(tras)                                    # cuando ya están dados todos los toques
	Engine.time_scale = cuanto
	ev.append([snappedf(tt, 0.001), "silencio_ini", 0])
	await f(int(dura * 60.0))
	Engine.time_scale = 1.0
	ev.append([snappedf(tt, 0.001), "silencio_fin", 0])

## Rondada · flic-flac · mortal atrás, con la palanca derecha
func _cadena(trozo: String) -> void:
	var sp: Dictionary = await _prepara_truco(trozo, 24.0, true)
	if sp.is_empty():
		return
	Settings.parkour_auto = false
	_estilo("lateral", sp, true)
	_fin = false
	var piloto := func() -> void:
		await f(18)
		joystick(true)
		await f(40)
		joystick(false)
		acro.rumbo = sp.rumbo
		acro.haz(["cadena:roundoff,bhs,flip_back"])
		while not acro.libre():
			await f(1)
		pl.camera_yaw = atan2(-(sp.rumbo as Vector3).x, -(sp.rumbo as Vector3).z)
		await f(40)
		_fin = true
	piloto.call()
	await rueda(tt + 12.0, 0.3)
	print("PLANO cadena → ", hechos, " ", "BIEN" if str(hechos).contains("Round-off") and str(hechos).contains("Backflip") else "MAL")

func _trae_sebas() -> void:
	sebas = Companero.new()
	sebas.name = "Companero"
	run.root.add_child(sebas)
	sebas.monta(game)
	if is_instance_valid(sebas.rotulo):
		sebas.rotulo.visible = false
	_con_sebas = true
	for i in 30:
		await get_tree().physics_frame
		sebas.vive(1.0 / 60.0, false)

## Los dos parados en lo alto, mirando la ciudad: primer plano que se acerca despacio
func _retrato(trozo: String) -> void:
	await _trae_sebas()
	var sp: Dictionary = await _prepara_truco(trozo, 20.0, true)
	if sp.is_empty():
		return
	var al: Vector3 = sp.al
	var lado := al.cross(Vector3.UP)
	await _ve_a(sp.sitio, 150, al)
	var t0 := tt
	_fin = false
	_cam = func() -> Array:
		var u := clampf((tt - t0) / 3.6, 0.0, 1.0)
		var cab := pl.global_position + Vector3.UP * 1.6
		var otro := sebas.cuerpo.global_position + Vector3.UP * 1.6
		var medio := cab.lerp(otro, 0.32)
		return [medio + al * lerpf(2.5, 1.9, u) + lado * lerpf(-0.5, -0.2, u) + Vector3.UP * lerpf(-0.12, 0.0, u), medio, 30.0]
	await rueda(tt + 3.6)

## De parado a toda velocidad y a frenar: la cámara empieza en los pies y se abre
func _arranque(trozo: String) -> void:
	await _trae_sebas()
	var sp: Dictionary = await _prepara_truco(trozo, 30.0, true)
	if sp.is_empty():
		return
	var rumbo: Vector3 = sp.rumbo
	var lado: Vector3 = -(sp.al as Vector3)
	var t0 := tt
	_fin = false
	_cam = func() -> Array:
		var u := clampf((tt - t0 - 0.9) / 1.8, 0.0, 1.0)
		var e := u * u * (3.0 - 2.0 * u)
		return [_ps + lado * lerpf(2.2, 4.4, e) + rumbo * lerpf(1.4, 0.9, e) + Vector3.UP * lerpf(0.22, 0.9, e), _ps + rumbo * 0.6 + Vector3.UP * lerpf(0.4, 1.05, e), lerpf(40.0, 36.0, e)]
	var piloto := func() -> void:
		await f(40)
		joystick(true)
		await f(120)
		joystick(false)
		await f(55)
		_fin = true
	piloto.call()
	await rueda(tt + 6.0, 0.2)
	print("PLANO arranque → ", hechos)

## Los dos a la carrera: travelling lateral, o de frente con la cámara retrocediendo
func _pareja(trozo: String, como: String) -> void:
	await _trae_sebas()
	var sp: Dictionary = await _prepara_truco(trozo, 34.0, true)
	if sp.is_empty():
		return
	var rumbo: Vector3 = sp.rumbo
	var lado: Vector3 = -(sp.al as Vector3)
	_fin = false
	if como == "lateral":
		_cam = func() -> Array:
			return [_ps + lado * 4.6 + rumbo * 0.2 + Vector3.UP * 0.8, _ps + Vector3.UP * 1.1 - rumbo * 0.4, 38.0]
	else:
		_cam = func() -> Array:
			return [_ps + rumbo * 5.6 + lado * 1.1 + Vector3.UP * 0.9, _ps + Vector3.UP * 1.25 - rumbo * 0.6, 36.0]
	var piloto := func() -> void:
		await f(10)
		joystick(true)
		await f(190)
		joystick(false)
		await f(50)
		_fin = true
	piloto.call()
	await rueda(tt + 6.0, 0.2)

## El plano del final: los dos llegan andando al borde y se quedan mirando la ciudad; la cámara sube por detrás
func _final(trozo: String) -> void:
	await _trae_sebas()
	var m: Dictionary = await _monumento(trozo)
	_mobiliario(false)
	var sp: Dictionary = _explanada(m, 20.0)
	if sp.is_empty():
		return
	var al: Vector3 = sp.al
	var lado := al.cross(Vector3.UP)
	var sitio: Vector3 = sp.sitio
	sitio += (sp.rumbo as Vector3) * 6.0                # dentro del trecho que se sabe llano
	_pon_sol(sitio, al, 2.0, -al)
	await _ve_a(sitio, 150, al)
	var t0 := tt
	var cima: Vector3 = (m.lugar as Vector3) + Vector3.UP * minf(float(m.alto) * 0.8, 70.0)
	_fin = false
	_cam = func() -> Array:
		var u := clampf((tt - t0) / 10.5, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - u, 2.2)                 # sale decidida y se va posando: bajo el título sigue moviéndose
		var medio := pl.global_position.lerp(sebas.cuerpo.global_position, 0.5)
		return [medio - al * lerpf(2.6, 5.2, e) + lado * lerpf(0.5, 0.0, e) + Vector3.UP * lerpf(0.55, 1.5, e), (medio + Vector3.UP * 1.5).lerp(cima, 0.10 + 0.45 * e), lerpf(40.0, 50.0, e)]
	var piloto := func() -> void:
		await f(680)
		_fin = true
	piloto.call()
	await rueda(tt + 11.0, 0.1)

## Una receta de parkour verificada (RecetasBcn): el sitio, la dirección y los toques los trae ella.
## cam: lateral | trasera | frontal | fija | dron | heroe · args: [distancia, alto, adelante(fija), lado(+1 dcha, -1 izda, 0 = el más despejado)]
func _receta(nombre: String, cam: String, args: Array, desde: int, hasta: int, con_sebas: bool) -> void:
	if con_sebas:
		await _trae_sebas()
	var r: Dictionary = RecetasBcn.receta(nombre, run, pl)
	Settings.parkour_auto = bool(r.auto)
	Settings.rotation_assist = int(r.asiste)
	for k: String in (r.get("ajustes", {}) as Dictionary):
		Settings.set(k, r.ajustes[k])
	var pos: Vector3 = r.pos
	var dir: Vector3 = (r.dir as Vector3).normalized()
	await _ve_a(pos - Vector3.UP * 0.3, 40, dir)
	var der := -dir.cross(Vector3.UP).normalized() * -1.0
	der = dir.cross(Vector3.UP).normalized()         # a la derecha de la marcha
	var lado := der * float(args[3])
	if float(args[3]) == 0.0:
		var li := 0.0
		var ld := 0.0
		for paso: float in [0.0, 4.0, 8.0]:
			li += _libre(pos + dir * paso + Vector3.UP * 1.3, -der, 12.0)
			ld += _libre(pos + dir * paso + Vector3.UP * 1.3, der, 12.0)
		lado = der if ld >= li else -der
	_pon_sol(pos, dir, 8.0, lado)
	var lejos: float = args[0]
	var alto: float = args[1]
	var fijo := pos + dir * float(args[2]) + lado * lejos + Vector3.UP * alto
	var t0 := tt
	match cam:
		"lateral":
			_cam = func() -> Array: return [_ps + lado * lejos + dir * 0.6 + Vector3.UP * alto, _ps + Vector3.UP * 1.1 + dir * 0.5, 38.0]
		"trasera":
			_cam = func() -> Array: return [_ps - dir * lejos + lado * 1.0 + Vector3.UP * alto, _ps + dir * 2.0 + Vector3.UP * 1.2, 46.0]
		"frontal":
			_cam = func() -> Array: return [_ps + dir * lejos + lado * 1.2 + Vector3.UP * alto, _ps + Vector3.UP * 1.2, 40.0]
		"fija":
			_cam = func() -> Array: return [fijo, pl.global_position + Vector3.UP * 1.1, 42.0]
		"dron":
			_cam = func() -> Array: return [_ps - dir * lejos * 0.8 + lado * lejos * 0.7 + Vector3.UP * alto, _ps + dir * 1.5 + Vector3.UP * 0.9, 48.0]
		"heroe":
			# arriba, por detrás, hasta que salta; en el aire, a su lado, cayendo con él; al final, en el suelo, esperándolo
			var suelo_cam := [Vector3.ZERO, 0.0]
			_cam = func() -> Array:
				if pl.global_position.y > pos.y - 2.5:
					return [_ps - dir * 4.2 + lado * 1.6 + Vector3.UP * 2.0, _ps + dir * 1.5 + Vector3.UP * 1.1, 50.0]
				if suelo_cam[0] == Vector3.ZERO:
					var abajo := _rayo(pl.global_position + Vector3.DOWN * 2.0, pl.global_position + Vector3.DOWN * 90.0)
					var base: Vector3 = abajo.position if not abajo.is_empty() else pl.global_position + Vector3.DOWN * 50.0
					suelo_cam[0] = base + dir * lejos + lado * 2.0 + Vector3.UP * alto
					suelo_cam[1] = base.y
					_corr = Vector3.ZERO
				var queda: float = pl.global_position.y - float(suelo_cam[1])
				if queda > 11.0:
					return [pl.global_position + dir * 6.5 + lado * 3.0 + Vector3.UP * 1.2, pl.global_position + Vector3.UP * 0.9, 46.0]
				return [suelo_cam[0], pl.global_position + Vector3.UP * 1.0, 44.0]
	_fin = false
	_rec = r
	_rec_f = 0
	var piloto := func() -> void:
		while _rec_f < mini(int(r.frames), hasta):
			await f(1)
		_fin = true
	piloto.call()
	# no se rueda el principio que no interesa: se deja correr sin dibujar
	while _rec_f < desde:
		await get_tree().physics_frame
		if _con_sebas:
			sebas.vive(1.0 / 60.0, false)
		run.distrito.reparte(pl.global_position)
		_ps = _ps.lerp(pl.global_position, 0.22)
	await rueda(tt + 20.0, 0.25)
	_rec = {}
	print("PLANO ", nombre, " → ", hechos, " visto ", r.get("visto", {}), " ", "BIEN" if (r.espera as Array).all(func(e: String) -> bool: return e.begins_with("~") or hechos.has(e)) else "MAL")

## Ensayo: todos los trucos de gesto, uno tras otro, en el mismo sitio (con --seco, sin dibujar)
func _explora(trozos: Array) -> void:
	_cam = func() -> Array: return [_ps + Vector3(4, 2, 4), _ps, 50.0]
	for t: String in trozos:
		var m: Dictionary = await _monumento(t)
		_mobiliario(false)
		for largo: float in [38.0, 26.0]:
			print("== ", t, " alto ", snappedf(float(m.alto), 1.0), " recta ", largo)
			if not _explanada(m, largo).is_empty():
				break
	_fin = true

func _prueba(trozo: String) -> void:
	var sp: Dictionary = await _prepara_truco(trozo, 20.0, true)
	if sp.is_empty():
		return
	Settings.parkour_auto = false
	_cam = func() -> Array: return [_ps + Vector3(4, 2, 4), _ps, 50.0]
	var B := Vector2(0, -1)
	var F := Vector2(0, 1)
	var L := Vector2(1, 0)
	var CK := Vector2(0.7, -0.7)
	var FT := Vector2(0.7, 0.7)
	for q: Array in [["Double Gainer", [B, B], true], ["Double Front", [F, F], true], ["Double Sideflip", [L, L], true], ["Full In", [B, B, L, L], true], ["Double Cork", [CK, CK], true],
			["Cork 1080", [CK, L, L], true], ["Front Full", [FT], true], ["Rudi", [F, L, L, L], true], ["Piru 540", [B, L, L, L], true], ["Piru", [B, L, L], true],
			["Double Full", [B, L, L, L, L], true], ["Cork 720", [CK, L], true], ["Sideflip", [Vector2(-1, 0)], true], ["Double Backflip", [B, B], false]]:
		await _ve_a((sp.sitio as Vector3) + (sp.rumbo as Vector3) * (0.0 if q[2] else 5.0), 40, sp.rumbo)
		hechos.clear()
		var caidas0 := _caidas
		if q[2]:
			joystick(true)
			await f(52)
		await gesto(q[1])
		joystick(true)
		await f(30)
		joystick(false)
		await f(25)
		print("  ", q[0], " (carrera)" if q[2] else " (parado)", " → ", hechos, " caídas ", _caidas - caidas0, "  ", "BIEN" if str(hechos).contains(String(q[0])) and _caidas == caidas0 else "MAL")
	_fin = true

var _caidas := 0
# ------------------------------------------------------------------ arranque

## La hora dorada: el sol bajo y cálido, sombras largas, el aire con algo de bruma
func _luz() -> void:
	var s: DirectionalLight3D = game.sun
	s.basis = Basis.looking_at(-SOL.normalized())
	s.light_color = Color(1.0, 0.74, 0.50)
	s.light_energy = 2.5
	var e: Environment = game.env.environment
	e.ambient_light_color = Color(0.62, 0.66, 0.84)
	e.ambient_light_energy = 0.95
	e.fog_light_color = Color(0.86, 0.72, 0.62)
	e.fog_density = 0.0016
	e.fog_sun_scatter = 0.45
	e.glow_intensity = 0.14                         # el halo del cielo se comía al atleta cuando la cámara mira hacia el sol
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 1.6
	e.background_energy_multiplier = 0.52          # cielo con color, no quemado
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.07
	e.adjustment_saturation = 1.12

func _ready() -> void:
	var a := {}
	for x in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if a.has("lista"):
		print("PLANOS ", " ".join(PLANOS.keys()))
		get_tree().quit()
		return
	var id := String(a.get("plano", ""))
	var plano: Array = PLANOS[id]
	out = String(a.get("out", ""))
	cada = maxi(int(a.get("cada", 1)), 1)
	seco = a.has("seco")
	_mide = a.has("mide")
	paso_f = 2 if String(a.get("fps", "60")) == "30" else 1
	DirAccess.make_dir_recursive_absolute(out)
	SaveData.reset_progress_for_tests()
	SaveData.progress.unlock_all = true
	Settings.slow_motion = false
	Settings.twist_slowmo = false
	Settings.giro_in_salto = false
	Settings.takeoff_cam = false
	Settings.rpg_survival = false
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	Settings.rotation_assist = 2
	if String(plano[0]) == "?":
		plano = plano.duplicate()
		plano[0] = "centro" if String(plano[1]) == "_arranca" else RecetasBcn.barrio_de(("truco@" if String(plano[1]) == "_salto" else "") + String(plano[2][0]))
	BcnDistrito.noche = id.begins_with("f_")          # las formas se ven mejor de noche
	run = BcnRun.entrar(game, String(plano[0]))
	pl = game.player
	acro = Acrobata.new(pl)
	game.router.scripted = _mando
	game.camera.set_process(false)
	pl.move_performed.connect(func(nombre: String, _q: float, _i: Dictionary) -> void:
		hechos.append(nombre)
		ev.append([snappedf(tt, 0.001), "giro" if nombre in ["Backflip", "Frontflip", "Sideflip", "Aerial", "Gainer", "Webster", "Cork", "Cork 720", "Piru", "360 Kick", "Cheat Gainer"] else "mano", 1]))
	pl.bailed.connect(func(_r: String) -> void: _caidas += 1)
	pl.landed.connect(func(r: Dictionary) -> void:
		ev.append([snappedf(tt, 0.001), "cae", snappedf(absf(float(r.get("impact", r.get("speed", 4.0)))), 0.1)])
		var tr: Dictionary = r.get("trick", {})
		if not tr.is_empty():
			hechos.append(String(tr.get("name", "?")) + ":" + String(r.get("quality", ""))))
	for q: Array in run.distrito.man.get("red", []):
		_barras.append(Vector2(float(q[0]), float(q[2])))
	for i in 60 * 6:
		await get_tree().physics_frame
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	ojo = Camera3D.new()
	ojo.far = 4000.0
	add_child(ojo)
	ojo.make_current()
	if not BcnDistrito.noche:
		_luz()
	await callv(String(plano[1]), plano[2])
	var fa := FileAccess.open(out + "/eventos.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify({"plano": id, "fotogramas": n, "fps": 60 / paso_f, "dura": n * paso_f / 60.0, "eventos": ev, "hechos": hechos}))
	fa.close()
	print("RODADO ", id, " ", n, " fotogramas (", snappedf(n * paso_f / 60.0, 0.1), " s)")
	get_tree().quit()
