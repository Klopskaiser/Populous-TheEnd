shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// Trailer Nr. 8, Anfang: dichte violette Schwaden im Raum, die sich verziehen. Auf dem Sehstrahl bis zur Tiefe des Bildes aufsummiert: Nahes
// taucht zuerst auf (Schilf, Leute auf dem Steg), die Steine und die Sonne zuletzt. Muster: strand_dunst.gdshader.

#include "moor_luft.gdshaderinc"

uniform float lauf = 0.0;         // 0..1, bei 1 ist alles frei
uniform sampler3D rausch : repeat_enable, filter_linear;
uniform sampler2D tiefe : hint_depth_texture, filter_nearest;
varying vec3 strahl;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	vec4 v = INV_PROJECTION_MATRIX * vec4(VERTEX.xy, 0.5, 1.0);
	strahl = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 0.0)).xyz;
}

void fragment() {
	vec3 r = normalize(strahl);
	vec3 von = CAMERA_POSITION_WORLD;
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(tiefe, SCREEN_UV).r, 1.0);
	float ende = min(length(w.xyz / w.w), 70.0);
	float weg = 1.0 - lauf;
	float stark = 0.62 * weg * sqrt(weg);
	float front = 16.0 * lauf * lauf;              // so weit ist es vor der Kamera schon frei
	float dach = mix(3.0, 26.0, weg);              // der Dunst sinkt dabei
	float duenn = mix(0.10, 0.60, lauf);           // und reisst in Ballen auseinander
	float durch = 1.0;
	vec3 licht = vec3(0.0);
	vec3 luft = moor_himmel(normalize(vec3(r.x, max(r.y, 0.0) * 0.5 + 0.03, r.z)), 0.0);
	float s = 0.3 + 0.1 * h12(FRAGCOORD.xy + 7.0);
	for (int i = 0; i < 72; i++) {
		float schritt = 0.12 + s * 0.0625;
		if (s > ende || durch < 0.01) {
			break;
		}
		vec3 p = von + r * min(s + schritt * 0.5, ende);
		vec3 q = p * vec3(0.026, 0.055, 0.026) + vec3(0.034, -0.012, 0.022) * film_zeit;
		float n = 0.62 * textureLod(rausch, q, 0.0).r + 0.38 * textureLod(rausch, q * 2.7 + 0.37, 0.0).r;
		n = mix(n, 0.5, smoothstep(1.25, 4.0, schritt));
		float dicht = stark * smoothstep(duenn - 0.22, duenn + 0.20, n) * smoothstep(front - 1.5, front + 7.0, s + 6.0 * (n - 0.5));
		dicht *= smoothstep(1.2, 0.3, p.y / (dach * (0.5 + n)));
		float a = 1.0 - exp(-dicht * min(schritt, ende - s + 0.01));
		licht += durch * a * luft * mix(0.94, 1.22, smoothstep(0.35, 0.65, n));
		durch *= 1.0 - a;
		s += schritt;
	}
	ALBEDO = licht;
	ALPHA = clamp(1.0 - durch, 0.0, 1.0);
}
