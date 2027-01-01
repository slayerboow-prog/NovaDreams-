# Protagonista (athlete.glb)

Cuerpo, piel, ojos, cejas (eyebrow004), pestañas, pelo (short02), camiseta (male_casualsuit06),
pantalón (male_worksuit01) y zapatillas (shoes05): **MakeHuman system assets, CC0 1.0**
(makehumancommunity.org), montados con MPFB 2 en Blender 4.2.

Reconstrucción v2 (dirección artística de PROFECT FREERUNN), con tres scripts:
- `tools/athlete/v2_build.py` (Blender): cuerpo atlético y proporcionado (macros y modificadores de
  hombro, brazos, espalda en V y mandíbula), esqueleto "game_engine" (el que sigue el BodyRig),
  camiseta de tirantes con sisas profundas, pantalón cargo con caída y bolsillos laterales,
  subdivisión de cuerpo y ropa, y oclusión ambiental horneada de cada pieza.
- `tools/athlete/v2_textures.py` (numpy + Pillow): piel con poros y brillo, camiseta negra con
  paneles grises, ribete blanco y logo P en pecho y espalda, pantalón cargo negro con costuras,
  bolsillos con tapeta, zapatillas blancas y negras y pelo castaño oscuro.
- `tools/athlete/v2_export.py` (Blender): texturas nuevas y glTF para Godot.

# Protagonista nuevo (atleta.glb) — en revisión

Montado con los scripts de `tools/atleta/` (cuerpo, patrón y simulación de la ropa, pliegues, montaje y texturas).
- Cuerpo, piel, ojos, cejas y pestañas: **MakeHuman system assets, CC0 1.0** (makehumancommunity.org), con MPFB 2.
- Relieve de la piel: Aksel skin normal, de Mindfront, CC0.
- Zapatillas: **"MaterialsVariantsShoe" © 2021 Shopify, licencia CC BY 4.0**
  (https://creativecommons.org/licenses/by/4.0/), modificadas (color, tamaño y variantes de material retiradas).
- Tejidos: Fabric061 y Fabric069 de ambientCG, CC0.
- Camiseta, pantalón, pelo, muñequeras y pendientes: hechos para este proyecto.
- Cuerpo base bajo la ropa (cuerpo.glb, cuerpo.jpg): malla y piel de MakeHuman, CC0; musculatura, bóxer y ajuste hechos para este proyecto.
