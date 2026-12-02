# PROFECT FREERUNN — CUP SYSTEM (modo competitivo)

Se entra desde el menú principal (**COMPETITIVO · COPAS**) o con el botón **MULTI** del juego.

## Copas, ligas y temporadas

- Ganar suma copas y perder resta. Cuántas depende de la dificultad (FÁCIL ±18/12, NORMAL ±28/24,
  DIFÍCIL ±42/38) y de la diferencia de copas con el rival (ganar a alguien con más copas da más;
  perder contra él quita menos). Racha: +1 por victoria seguida a partir de la 3.ª (máx. +5).
  Por debajo de 100 copas las derrotas quitan la mitad.
- 17 ligas: Bronce I–III, Plata I–III, Oro I–III, Platino I–III, Diamante I–III, Maestro y Leyenda.
- Temporadas de 28 días. Al empezar una nueva, las copas por encima de 500 bajan a la mitad y se
  gana el emblema de la mejor liga alcanzada.
- Recompensas solo estéticas (títulos, emblemas, celebraciones, efectos, aspectos), por récord de
  copas. Se equipan en RECOMPENSAS.
- Salir de una partida empezada (o cerrar la app) cuenta como derrota con un 25 % más de castigo.

## Modos 1 vs 1

El rival es otro atleta con el mismo controlador, la misma física y las mismas animaciones. Los dos
atletas no chocan entre sí (nadie puede bloquear al otro).

- **FLIP CHALLENGE**: 3 rondas de 20 s desde torres gemelas de 4 m (arena competitiva, x ≈ −145…−99,
  z ≈ −155). FÁCIL = playa (recepciones permisivas), NORMAL = césped, DIFÍCIL = asfalto (forzado y
  caídas muy caros). Nota = dificultad + rotaciones + ejecución + control del cuerpo + precisión en
  la diana − errores.
- **RACE**: misma salida y checkpoints en orden (los atajos no cuentan). Caer vuelve al último
  checkpoint con el reloj corriendo. Gana el tiempo real de meta. Circuitos: Sprint del parque
  (FÁCIL), Slalom técnico (NORMAL) y Línea alta (DIFÍCIL).
- **FREESTYLE BATTLE**: 60 s exactos. Puntúa dificultad, combos (recepciones seguidas), variedad
  (bonus por truco nuevo) y recepciones limpias; caer resta 150; repetir un truco vale 100 %, 70 %,
  45 %, 25 %, 10 % y después 5 %.

## Online (Supabase)

- Proyecto Supabase `profect-freerunn` (Europa). Código del servidor en
  `server/supabase/functions/cups/index.ts` (función Edge `cups`).
- El juego nunca escribe en la base de datos: las tablas (`profiles`, `tickets`, `matches`) tienen RLS
  sin políticas y solo la función (servidor) las usa.
- Cada dispositivo se registra con un id y un secreto aleatorios (`user://online.cfg`; el servidor
  guarda solo el hash).
- Emparejamiento por copas: ±60 al empezar, la ventana se abre 20 copas por segundo. Si en 15 s no
  hay nadie, se juega contra un rival del juego, registrado igual en el servidor.
- Durante la partida, cada jugador envía 8 veces por segundo su pose completa y su marcador por un
  canal de Supabase Realtime: el rival se ve moverse de verdad.
- Al terminar, cada jugador informa su resultado. El servidor comprueba que sea posible, lo
  contrasta con lo que vio el rival (si no coincide, la partida no cuenta) y aplica las copas una
  sola vez. Si un rival se desconecta: gana el que queda si la partida iba por la mitad o más; si
  no, no cuenta.
- Sin conexión, todo funciona en local contra rivales del juego.

Limitación conocida: el servidor no puede repetir la física de la partida, así que no puede
comprobar cada truco. Se protege con límites de puntuación y tiempo y con el cruce de los dos
marcadores.

## Identidad visual (PROFECT ARENA)

- Código: `scripts/ui/arena_style.gd` (paleta, tipografías, formas, iconos, insignias, fondo animado),
  `scripts/ui/comp_ui.gd` (pantallas), `scripts/ui/main_menu_arena.gd` (menú principal) y
  `scripts/competitive/arena_decor.gd` (vestido 3D de la arena).
- Formas chaflanadas e inclinadas; azul noche profundo con haces de luz diagonales; cada modo con
  su color (FLIP ámbar, RACE cian, BATTLE magenta), oro para las copas, verde/rojo solo para
  victoria y derrota, cian para ti y rojo para el rival.
- Tipografía Barlow Condensed (titulares y cifras) y Barlow (textos), licencia OFL
  (`assets/fonts/CREDITS.md`).
- Todo entra animado: tarjetas que suben, cifras que cuentan, destello en el botón principal,
  presentación VS a pantalla partida, cuenta atrás con onda, confeti en la victoria.
- La decoración 3D de la arena se fusiona en una malla por material (pocas llamadas de dibujo);
  los paneles luminosos usan emisión suave, sin efectos de posprocesado.
