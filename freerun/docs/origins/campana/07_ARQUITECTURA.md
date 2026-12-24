# LA RUNA DEL ORIGEN · Arquitectura técnica (lo que existe)

| Pieza | Archivo | Qué hace |
|---|---|---|
| Guion | `historia/*.txt` | Único texto de la campaña. Lo lee el juego y de él salen los documentos. |
| Lector | `scripts/historia/guion.gd` | Escenas, tipos, expresión de cada frase, títulos de capítulo. |
| Progreso | `scripts/historia/campana.gd` | Escenas vistas, documentos y fragmentos en `SaveData.records["campana"]`. Las partidas antiguas siguen valiendo. |
| Diálogo | `scripts/historia/dialogo.gd` | Cola de conversaciones, cuadro, retrato, cuerpo entero y presentación de expedición. |
| Retratos y voces | `scripts/historia/retratos.gd` | Carga y suelta las ilustraciones; busca la grabación de cada frase. |
| Ilustraciones | `assets/historia/sebastian/` | Siete retratos y el cuerpo entero, con `tools/historia/retratos.py`. La hoja original no se guarda. |
| Voces | `assets/voz/sebastian/` | Vacía. Ver `GRABACION_SEBASTIAN.md`. |
| Marcas de voz | `historia/voz.json` | Cambios de expresión por segundo dentro de una frase. |

## Cómo se enlaza con Ruinas
`RuinasRun.cuenta("id")` pide una escena. No cambia jugabilidad, recompensas ni controles. Reutiliza `OriginsHud`, sus carteles, las misiones y el guardado.

## Reglas del diálogo
- No quita el control y no habla encima de un cartel ni con el menú abierto.
- Una escena se oye una vez por partida; si se corta a medias, puede volver a salir.
- Hoy se enseña el retrato de Sebastián mientras habla él; los demás salen con nombre y color.

## Interruptor
`Campana.abierta` está en `false`. Se abrirá cuando exista el prólogo jugable; con ella cerrada, Ruinas funciona como antes.

## Por construir
Cinemáticas, documentos que se recogen, mapa de investigación, el Nexo, inventario de reliquias, estado del antagonista y punto de reanudación por expedición.

## Límites reales
- Los retratos son ilustraciones fijas: cambian de expresión, no mueven los labios.
- Los retratos pequeños miden unos 300 puntos de alto en la hoja; más grandes perderían nitidez.
- Cinco mundos con acabado final y escala enorme son muchas entregas; en la web cada mundo tendrá que ir en su propio paquete, como ya va Ruinas.
