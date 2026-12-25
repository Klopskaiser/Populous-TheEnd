shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Trailer Nr. 8: Brave zerfaellt in Licht, Stoffe mit Normalenbild (Haut, Schurz, Leder, Eisen).
#define MIT_NORMAL
#include "moor_aufloesen_stoff.gdshaderinc"
