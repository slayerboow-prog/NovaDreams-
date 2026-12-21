# PROJECT FREERUN — Documento maestro de dirección, calidad y desarrollo

Versión 1.0 · 21-12-2026. Referencia estratégica del proyecto, escrita por el propietario.
Resumen operativo; el texto completo lo aportó el propietario en la sesión de desarrollo.

## Visión
Videojuego deportivo de parkour, freerunning, tricking y acrobacias para móvil, con acabado
comercial (no prototipo). El jugador debe sentir que controla a un atleta real dentro de un juego
espectacular: ni simulador rígido ni movimientos exagerados.

## Restricciones
- Trabajo solo en `freerun/`. No tocar `roblox/` ni `pagos/`.
- No publicar sin autorización expresa del propietario.
- Sin monetización con dinero real sin decisión expresa.
- No romper ni simplificar sistemas existentes; refactorizar de forma gradual y verificable.
- Calidad antes que cantidad.

## Prioridades (orden estratégico)
1. Rendimiento móvil estable y medido (objetivo 60 fps en iPhone 15 Pro Max).
2. Animaciones: naturalidad biomecánica.
3. Cámara.
4. Movimientos: catálogo fiable (auditoría de los 124).
5. Audio y música.
6. Academy / aprendizaje.
7. Progresión RPG.
8. Identidad de cada modalidad.
9. Online: estabilidad, seguridad, escala.
10. Editor y generación de circuitos.

## Fases
1. **Consolidación del núcleo**: rendimiento, controlador, animaciones, transiciones, controles
   táctiles, auditoría de movimientos, aterrizajes, cámara, pruebas en iPhone.
2. **Experiencia completa**: tutorial práctico, audio, pantallas finales, interfaz, tienda, logros,
   ajustes, progresión, recompensas.
3. **Profundidad y contenido**: movimientos prioritarios, desafíos, recorridos, escenarios.
4. **Comunidad y competición**: online con usuarios reales, temporadas, clasificaciones, eventos.
5. **Preparación comercial**: validación Android/iOS, privacidad, seguridad, identidad, lanzamiento.

## Estados de un movimiento
IMPLEMENTADO Y VALIDADO · IMPLEMENTADO CON LIMITACIONES · NO IMPLEMENTADO ·
IMPLEMENTADO PERO CON ERRORES · PENDIENTE DE VALIDACIÓN EN DISPOSITIVO.
No marcar como completo solo porque exista una función con su nombre.

## Rendimiento: qué registrar
FPS medios y mínimos, tiempo de frame, memoria, tiempo de carga, picos con efectos, escenarios
complejos, degradación en sesiones largas. Medir antes y después de cada optimización, con
dispositivo, escenario, configuración, duración y pérdidas de calidad. No declarar objetivos
alcanzados sin medición en el dispositivo.

## Protocolo de trabajo
1. Una tarea, un objetivo. Antes de implementar: inspeccionar, dependencias, problemas, propuesta,
   cómo se validará.
2. Después: pruebas relacionadas y batería completa, sin regresiones, medir rendimiento si aplica.
3. Los tests no sustituyen la calidad real (visual, sensación, comodidad en el dedo).
4. Informe final de cada tarea: problema, archivos, cambios, qué se conserva, pruebas y resultados
   exactos, qué se probó en dispositivo real, limitaciones, pendientes y recomendación.

## Criterios de producto comercial
Jugabilidad (controles cómodos, respuesta precisa, animaciones naturales, combos satisfactorios),
calidad visual (sin elementos provisionales), rendimiento estable documentado, experiencia de
usuario (tutorial, menús, progresión), contenido variado y validado, fiabilidad (guardado, online,
errores, publicaciones controladas).
