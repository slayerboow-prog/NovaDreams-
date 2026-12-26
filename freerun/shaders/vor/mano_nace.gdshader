shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;
// La misma mano mientras aparece; al terminar se cambia por mano.gdshader, que es opaca y más barata.
#define NACE
#include "res://shaders/vor/mano.gdshaderinc"
