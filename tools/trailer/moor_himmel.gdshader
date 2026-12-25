shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

// Trailer Nr. 8: Himmelskuppel ueber dem Spiegelmoor.

#include "moor_luft.gdshaderinc"
varying vec3 welt;

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = moor_himmel(normalize(welt - CAMERA_POSITION_WORLD), 1.0);
}
