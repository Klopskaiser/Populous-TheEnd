shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: das hochgerissene Wasser regnet nach dem Zusammenbruch herab, im wiederkehrenden Licht glitzern die Tropfen. Jede Instanz
// ist ein Platz im Blickfeld (INSTANCE_CUSTOM: vier Zufallszahlen), an dem immer wieder ein Tropfen faellt; alles aus der Bildzeit.

#include "gemeinsam.gdshaderinc"

uniform vec2 auge = vec2(0.05, 5.42);       // Kamera (x, z)
uniform vec2 blick = vec2(-0.60, -0.80);
uniform vec4 schauer = vec4(17.38, 17.95, 18.05, 18.75);     // Beginn, voll, laesst nach, letzter Tropfen loest sich (s)
uniform float tag = 1.0;
varying flat vec4 art;            // x Deckung, y Glitzern, z Weichheit

float wurf(float a, float b) {
	return h12(vec2(a * 91.7 + 3.1, b * 17.3 + 5.9));
}

void vertex() {
	vec4 z = INSTANCE_CUSTOM;
	float t = film_zeit - 20.0;
	float w = (z.x - 0.5) * 1.30;
	vec2 r = vec2(blick.x * cos(w) - blick.y * sin(w), blick.x * sin(w) + blick.y * cos(w));
	float weit = mix(0.55, 26.0, pow(z.y, 1.7));
	float oben = 1.55 + weit * 0.42;
	float v = mix(3.4, 5.4, z.z);
	float dauer = (oben + 0.15) / v;
	float takt = t / dauer + z.w * 7.0;
	float k = floor(takt);
	float s = (takt - k) * dauer;
	float los = t - s;
	float da = smoothstep(schauer.x, schauer.y, los) * (1.0 - smoothstep(schauer.z, schauer.w, los));
	vec3 ort = vec3(auge.x + r.x * weit, oben - v * s, auge.y + r.y * weit);
	float viel = wurf(z.x + z.w, k);
	float weich = smoothstep(1.3, 0.6, weit);
	float breit = max(0.0014 + 0.0016 * z.z * z.z, weit * 0.00095);
	float glanz = wurf(z.y + z.w, floor(t * 12.0 + z.x * 9.0));
	glanz = pow(glanz, 7.0);
	breit *= 1.0 + 0.8 * glanz;
	art = vec4(mix(0.55, 0.40, weich) * smoothstep(0.0, 0.05, ort.y), glanz, weich, 0.0);
	vec3 m = (VIEW_MATRIX * vec4(ort, 1.0)).xyz;
	vec3 hoch = normalize((VIEW_MATRIX * vec4(0.03, 1.0, 0.0, 0.0)).xyz);
	vec3 quer = normalize(cross(hoch, m));
	m += quer * VERTEX.x * breit + hoch * VERTEX.y * (breit + v * mix(0.013, 0.0045, smoothstep(6.0, 0.8, weit)));
	if (viel > da || ort.y < 0.0) {
		m = vec3(0.0, 0.0, 10.0);
	}
	VERTEX = m;
	POSITION = PROJECTION_MATRIX * vec4(m, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = smoothstep(1.0, mix(0.35, 0.15, art.z), r) * art.x * mix(0.75, 1.0, tag);
	vec3 farbe = vec3(0.80, 0.94, 0.98) * mix(0.62, 1.0, tag) + vec3(1.0, 0.97, 0.88) * (0.45 * smoothstep(0.6, 0.0, length(p - vec2(-0.1, -0.35))) + 1.5 * art.y) * tag;
	a = min(a * (1.0 + 0.8 * art.y), 1.0);
	ALBEDO = farbe * a;
	ALPHA = a;
}
