shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Trailer Nr. 8: Brave zerfaellt in Licht, Stoffe ohne Normalenbild (Haar, Augen, Zaehne).
#include "moor_aufloesen_stoff.gdshaderinc"
