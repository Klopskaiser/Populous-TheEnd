shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// Trailer Nr. 6: die Unterschrift. Unter der Kralle glueht der Strich, dahinter verkohlt er. UV.x = Zeitpunkt (s), UV.y quer.

#include "gemeinsam.gdshaderinc"

uniform float jetzt = 0.0;

void fragment() {
	float alt = jetzt - UV.x;
	float quer = abs(UV.y * 2.0 - 1.0);
	float glut = exp(-max(alt, 0.0) / 0.28);
	float strich = smoothstep(0.62, 0.40, quer + (rau2(UV * vec2(60.0, 3.0)) - 0.5) * 0.25);
	float hof = smoothstep(1.0, 0.45, quer);
	vec3 heiss = mix(vec3(1.1, 0.20, 0.02), vec3(1.9, 0.95, 0.28), smoothstep(0.55, 1.0, glut));
	ALBEDO = mix(mix(vec3(0.10, 0.035, 0.012), vec3(0.014, 0.008, 0.006), strich), heiss, glut * mix(0.55, 1.0, strich));
	ALPHA = step(0.0, alt) * max(strich, hof * (0.35 + 0.35 * glut));
}
