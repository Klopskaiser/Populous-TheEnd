shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// Trailer Nr. 8: der blasse violette Dunst. Tafel ueber dem ganzen Bild; auf dem Sehstrahl bis zur Tiefe des Bildes: gleichmaessige Ferne,
// flache Schwaden ueber dem Wasser und der Schein der Ritualkammer darin.

#include "moor_luft.gdshaderinc"

uniform sampler3D rausch : repeat_enable, filter_linear;
uniform sampler2D tiefe : hint_depth_texture, filter_nearest;
uniform float ferne = 0.017;         // Dichte je Meter
uniform float schwaden = 0.16;
uniform float schleier = 0.9;
uniform float nah = 0.40;            // so viel der Schwaden bleibt dicht vor der Linse, voll ab etwa 9 m: Nahes behaelt Zeichnung
uniform vec3 kern = vec3(0.0, 2.6, 0.0);   // Licht ueber dem Altar
uniform vec3 kern_farbe = vec3(0.50, 0.17, 1.0);
uniform float kern_stark = 0.30;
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
	float ende = length(w.xyz / w.w);
	bool himmel = ende > 400.0;
	vec3 luft = moor_himmel(normalize(vec3(r.x, max(r.y, 0.0) * 0.5 + 0.015, r.z)), 0.0);
	vec3 licht = vec3(0.0);
	float durch = 1.0;
	float s = 0.4 + 0.125 * h12(FRAGCOORD.xy);
	float bis = min(ende, 90.0);
	for (int i = 0; i < 80; i++) {
		float schritt = 0.11 + s * 0.0475;
		if (s > bis || durch < 0.02) {
			break;
		}
		vec3 p = von + r * min(s + 0.5 * schritt, bis);
		vec3 q = p * vec3(0.030, 0.085, 0.030) + vec3(0.010, 0.0, 0.016) * film_zeit;
		float n = 0.62 * textureLod(rausch, q, 0.0).r + 0.38 * textureLod(rausch, q * 2.7 + 0.37, 0.0).r;
		n = mix(n, 0.5, smoothstep(1.5, 4.5, schritt));
		float flach = exp(-max(p.y, 0.0) / (0.35 + 1.1 * n)) * smoothstep(0.40, 0.68, n);
		if (p.y < 1.1) {          // Schleier dicht ueber dem Wasser, sie ziehen sichtbar
			float z = textureLod(rausch, p * vec3(0.055, 0.35, 0.13) + vec3(0.034, 0.0, 0.012) * film_zeit, 0.0).r;
			flach += schleier * smoothstep(0.46, 0.66, mix(z, 0.5, smoothstep(1.0, 3.0, schritt))) * smoothstep(1.1, 0.05, p.y + 0.35 * (0.5 - n)) * smoothstep(4.0, 9.0, s);
		}
		float a = 1.0 - exp(-schwaden * mix(nah, 1.0, smoothstep(1.5, 9.0, s)) * flach * min(schritt, bis - s + 0.01));
		licht += durch * a * luft * mix(0.90, 1.12, n);
		durch *= 1.0 - a;
		s += schritt;
	}
	// gleichmaessige Ferne, am Boden dichter
	float fern = himmel ? smoothstep(0.16, 0.0, r.y) * 0.9 : 1.0 - exp(-ferne * max(ende - 6.0, 0.0));
	licht = licht + durch * fern * luft;
	durch *= 1.0 - fern;
	// Schein: Licht eines Punktes laengs des Strahls (geschlossen gerechnet)
	vec3 zu = kern - von;
	float t0 = dot(zu, r);
	float d = sqrt(max(dot(zu, zu) - t0 * t0, 0.0)) + 0.30;
	float schein = (atan((ende - t0) / d) - atan(-t0 / d)) / d;
	licht += kern_farbe * schein * kern_stark * 0.35;
	ALBEDO = licht;
	ALPHA = clamp(1.0 - durch, 0.0, 1.0);
}
