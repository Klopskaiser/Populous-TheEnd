shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: nach dem Sturm brechen Lichtstrahlen schraeg durch die Wolken. Eine Flaeche 55 m vor der Kamera (strand.gd), damit sie auch
// vor den Bergen stehen; gerechnet wird je Blickrichtung (strahlen in strand_himmel.gdshaderinc).

#include "gemeinsam.gdshaderinc"
#include "strand_himmel.gdshaderinc"

uniform float kraft = 0.0;
varying vec3 dir;

void vertex() {
	dir = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
}

void fragment() {
	vec3 d = normalize(dir);
	ALBEDO = vec3(0.27, 0.33, 0.36) * kraft * strahlen(d) * smoothstep(-0.05, 0.02, d.y) * mix(1.0, 0.35, smoothstep(0.10, 0.45, d.y));
}
