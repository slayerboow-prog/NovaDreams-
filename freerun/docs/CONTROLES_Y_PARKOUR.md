# Controles y parkour automático

## Botones
- **SALTO**: abajo del todo a la derecha. A su alrededor, cinco trucos más pequeños.
- **⇄** (pequeño): cambia los cinco trucos por los siguientes.
  1. Backflip · Frontflip · Sideflip · Rondada · Flic-flac
  2. Chutada · Webster · Rueda · Palm · Wall (gainer: Back Flip con el joystick hacia delante)
  3. Cork · Doble mortal · Piru · Rueda · Dive roll
- Todo se puede mover y cambiar en Ajustes → Editar controles.

## SALTO tocado delante de un obstáculo
Despacio: menos de 4,2 m/s. Rápido: más de 6,4 m/s.

| Obstáculo | Despacio | Normal | Rápido |
|---|---|---|---|
| Barandilla baja (menos de 0,75 m) | Step Vault | Speed Vault | Speed Vault |
| Barandilla media (0,75–0,95 m) | Lazy Vault | Thief Vault | Speed Vault |
| Barandilla alta (0,95 m o más) | Lazy Vault | Reverse Vault | Dash Vault |
| Barandilla o muro fino en diagonal (más de 28°) | Lazy Vault | Lazy Vault | Lazy Vault |
| Muro o caja baja (menos de 0,55 m) | Step Vault | Step Vault | Speed Vault |
| Muro estrecho (0,3–0,65 m de fondo) | Lazy Vault | Speed Vault | Dash Vault si mide 0,95 m o más; si no, Speed Vault |
| Caja (0,65–1,5 m de fondo) | Lazy Vault | Speed Vault hasta 1,05 m de fondo; Thief Vault si es más honda | Dash Vault |
| Caja honda (1,5–2,2 m) | se sube | se sube | Dash Vault (hasta 1,2 m de alto) |
| Más de 2,2 m de fondo, o con un escalón más alto detrás | se sube | se sube | se sube |
| Con caída de más de 1,2 m al otro lado | Turn Vault | Turn Vault | Turn Vault |

## SALTO mantenido corriendo
Sin obstáculo, zambullida. Al llegar a un obstáculo:

| Fondo | Movimiento |
|---|---|
| Menos de 1,45 m | Kong |
| 1,45–2,7 m | Double Kong |
| Más de 2,7 m, o alto (más de 1,2 m) y hondo (más de 1,6 m) | Kong Up (queda encima) |

**Kong → mortal**: se pulsa con las piernas ya por la mitad del obstáculo. El mortal sigue con la
velocidad y la altura del Kong, más un pequeño empuje de manos (unos centímetros).

## Suciedad (`scripts/player/suciedad.gd`)
Cada voltereta o caída mancha según el suelo: arena 1 nivel, tierra y ruinas 0,75, hierba 0,5,
hormigón 0,34, madera 0,2, colchonetas y goma nada. Tres niveles. Tras 3 s quieto el atleta se sacude
solo y queda limpio; si se mueve antes, sigue sucio. Nadar también limpia.

## Música (`scripts/fx/musica.gd`)
`assets/music/menu.*` en el menú y `assets/music/accion.*` en Origins, Desafíos y Competitivo.
