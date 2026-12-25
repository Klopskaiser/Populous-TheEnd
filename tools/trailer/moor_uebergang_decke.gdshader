shader_type canvas_item;
render_mode unshaded;

// Trailer Nr. 8, Anfang: Bildebene aus Dunst. Bei lauf = 0 genau das Weiss vom Ende der Nr. 7, dann violett; sie reisst wolkig von der Mitte
// her auf.

#include "gemeinsam.gdshaderinc"

uniform float lauf = 0.0;                              // 0..1, bei 1 ist sie weg
uniform float weiss = 0.941;
uniform vec3 violett = vec3(0.770, 0.690, 0.880);      // Bildwert des Moordunstes

void fragment() {
	vec2 p = (UV - vec2(0.5)) * vec2(1.78, 1.0);
	float t = film_zeit - 20.0;
	vec2 weg = vec2(0.10, -0.05) * t;
	vec2 wirbel = vec2(fbm2(p * 1.6 + weg + 3.1, 3), fbm2(p * 1.6 - weg + 8.7, 3)) - 0.44;
	float n = fbm2(p * vec2(1.5, 2.3) * (1.0 - 0.18 * t) + wirbel * 1.3 + weg * 2.0 + 5.0, 5) / 0.97;
	// die Farbe zieht in denselben Ballen ein, nicht ueberall gleichzeitig
	float f = clamp((lauf * 3.2 - n) / 0.9, 0.0, 1.0);
	f = f * f * (3.0 - 2.0 * f);
	vec3 col = mix(vec3(weiss), violett * mix(1.10, 0.92, smoothstep(0.3, 0.7, n)), f);
	// aufreissen: duenne Stellen zuerst, zur Bildmitte etwas eher
	float spaet = clamp(1.25 * (n - 0.28) + 0.20 * length(p), 0.0, 1.0);
	float a = clamp(1.0 - ((lauf - 0.16) / 0.84 * 1.45 - spaet) / 0.45, 0.0, 1.0);
	COLOR = vec4(min(col, vec3(1.0)), a * a * (3.0 - 2.0 * a));
}
