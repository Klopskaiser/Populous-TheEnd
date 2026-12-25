shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// Trailer Nr. 7, Schluss: weisser Dunst zieht vom Meer her ueber die Bucht, zuerst als flache Schwaden, dann immer hoeher und naeher. Tafel
// ueber dem ganzen Bild; auf dem Sehstrahl bis zur Tiefe des Bildes aufsummiert, was nah steht, bleibt also am laengsten sichtbar.

#include "gemeinsam.gdshaderinc"

uniform float lauf = 0.0;         // 0..1 (strand_dunst.gd)
uniform float weiss = 0.90;       // so hell, dass es im fertigen Bild 240 wird
uniform vec2 vom_meer = vec2(-0.62, -0.78);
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
	float ende = min(length(w.xyz / w.w), 140.0);
	if (r.y < -0.001) {
		ende = min(ende, (von.y + 0.1) / -r.y);
	}
	float front = mix(70.0, -8.0, lauf);
	float dach = mix(1.0, 24.0, lauf * lauf * lauf) + 1.4 * lauf;
	float stark = mix(0.05, 0.40, pow(lauf, 1.5));
	float durch = 1.0;
	float licht = 0.0;
	float s = 0.9 + 0.14 * h12(FRAGCOORD.xy);
	for (int i = 0; i < 38; i++) {
		float schritt = 0.26 + s * 0.145;
		if (s > ende || durch < 0.01) {
			break;
		}
		vec3 p = von + r * min(s + schritt * 0.5, ende);
		vec3 q = p * vec3(0.022, 0.050, 0.022) + vec3(0.030, -0.006, 0.040) * film_zeit;
		float n = 0.62 * textureLod(rausch, q, 0.0).r + 0.38 * textureLod(rausch, q * 2.7 + 0.37, 0.0).r;
		n = mix(n, 0.5, smoothstep(2.0, 8.0, schritt));      // fern sind die Schritte groesser als die Ballen
		float m = dot(p.xz - von.xz, vom_meer);
		float da = smoothstep(front - 5.0, front + 28.0, m + 26.0 * (n - 0.5));
		float hoehe = smoothstep(1.0, 0.15, p.y / (dach * (0.45 + 1.3 * n)));
		float dicht = stark * da * hoehe * mix(smoothstep(0.32, 0.66, n), 1.0, smoothstep(0.55, 0.95, lauf));
		float a = 1.0 - exp(-dicht * min(schritt, ende - s + 0.01));
		licht += durch * a * mix(0.80, 1.05, smoothstep(0.30, 0.65, n));
		durch *= 1.0 - a;
		s += schritt;
	}
	float a = 1.0 - durch;
	// Himmel und Ferne fallen zuletzt ganz zu
	float fern = smoothstep(0.40, 1.0, lauf) * smoothstep(6.0, 60.0, length(w.xyz / w.w));
	licht = mix(licht, 1.0, fern);
	a = mix(a, 1.0, fern);
	licht = mix(licht, a, smoothstep(0.55, 0.95, lauf));
	ALBEDO = vec3(licht * weiss);
	ALPHA = clamp(a, 0.0, 1.0);
}
