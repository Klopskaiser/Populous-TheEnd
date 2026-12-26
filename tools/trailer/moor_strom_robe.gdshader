shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 8: Zusatzlage (next_pass) auf Robe, Guertel und Krallen der Fuchsmagierin: das Licht des Schreins laeuft darunter weiter.

#include "moor_strom_koerper.gdshaderinc"

uniform float staerke = 1.0;

void vertex() {
	weg = CUSTOM0.xy;
	still = CUSTOM1.xyz;
}

void fragment() {
	vec2 licht = durchstroemt(film_zeit - 20.0);
	float kante = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(vec3(0.42, 0.10, 0.95), vec3(0.72, 0.38, 1.25), licht.y * licht.x) * licht.x * staerke * (0.62 + 0.60 * kante);
}
