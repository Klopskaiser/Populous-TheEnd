shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Trailer Nr. 8: der Spiegelteich. `spiegel` ist das Bild der gespiegelten Kamera (moor.gd), linear und auf dem Kopf. Das Wasser steht fast
// still; Tropfen (x, z, Zeit) werfen Ringe.

#include "gemeinsam.gdshaderinc"

uniform sampler2D spiegel : filter_linear, repeat_disable;
uniform sampler2D hoehe : filter_linear, repeat_disable;
uniform float breit = 160.0;
uniform float dunkel = 0.0;
uniform vec4 tropfen[12];
varying vec3 welt;

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float spiegelhoehe(vec2 p, float t) {
	float w = 0.0016 * (fbm2(p * vec2(1.1, 2.3) + vec2(t * 0.05, t * 0.11), 3) + 0.5 * fbm2(p * 4.0 - vec2(t * 0.13, t * 0.07), 2));
	for (int i = 0; i < 12; i++) {
		float a = t - tropfen[i].z;
		if (a > 0.0 && a < 5.0) {
			float r = length(p - tropfen[i].xy);
			float x = r - a * 0.42;
			w += 0.0022 * tropfen[i].w * sin(x * 42.0) * exp(-x * x * 26.0) * exp(-a * 0.75) / (0.35 + r);
		}
	}
	return w;
}

// Blaettchen in versetzten Zellen; weit weg nur noch ihr Mittel
vec4 linsen(vec2 p, float dichte, float weit) {
	if (dichte < 0.01) {
		return vec4(0.0);
	}
	const float GROSS = 0.0155;
	vec2 q = p / GROSS;
	vec2 z0 = floor(q);
	vec3 farbe = vec3(0.0);
	float da = 0.0;
	float px = max(length(fwidth(q)), 0.02);
	float fern = smoothstep(0.5, 1.6, px);
	if (fern < 1.0) {
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 z = z0 + vec2(float(i), float(j));
				float a = h12(z + 0.7);
				if (a > dichte * 1.05) {
					continue;
				}
				vec2 m = z + 0.5 + 0.42 * (vec2(h12(z + 13.1), h12(z + 27.7)) - 0.5) * 2.0;
				vec2 d = q - m;
				float w = h12(z + 5.3) * TAU;
				d = mat2(vec2(cos(w), sin(w)), vec2(-sin(w), cos(w))) * d;
				float r = 0.40 + 0.22 * h12(z + 41.0);
				// zwei verwachsene Blaettchen
				float k = min(length(d - vec2(0.12, 0.0)), length(d + vec2(0.16, 0.10)) + 0.10) - r;
				float an = smoothstep(px * 0.6, -px * 0.6, k);
				vec3 f = mix(vec3(0.042, 0.062, 0.030), vec3(0.098, 0.100, 0.066), h12(z + 77.0)) * (0.75 + 0.5 * smoothstep(-r, 0.0, k)) + vec3(0.055, 0.042, 0.080) * smoothstep(0.25, 0.0, length(d - vec2(0.05, 0.12)));
				farbe = mix(farbe, f, an);
				da = max(da, an);
			}
		}
	}
	return vec4(mix(farbe, vec3(0.080, 0.084, 0.062), fern), mix(da, dichte * 0.70, fern) * 0.94);
}

void fragment() {
	float t = film_zeit - 20.0;
	vec2 p = welt.xz;
	float weit = length(CAMERA_POSITION_WORLD - welt);
	float e = clamp(weit * 0.0025, 0.008, 0.2);
	float w = spiegelhoehe(p, t);
	vec2 g = vec2(spiegelhoehe(p + vec2(e, 0.0), t) - w, spiegelhoehe(p + vec2(0.0, e), t) - w) / e;
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	vec3 v = normalize(CAMERA_POSITION_WORLD - welt);
	float fres = 0.02 + 0.98 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	vec3 nv = (VIEW_MATRIX * vec4(n - vec3(0.0, 1.0, 0.0), 0.0)).xyz;
	vec2 weg = vec2(nv.x, -nv.y) * 0.42;
	weg /= 1.0 + length(weg) / 0.030;            // steile Ringe verziehen das Spiegelbild nicht zu Flecken
	vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + weg;
	// vier Abtastungen im Bildpunkt, sonst flimmern die Kanten in den Ringen
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec3 bild = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 o = vec2(i < 2 ? -0.375 : 0.125, (i % 2) == 0 ? -0.125 : 0.375) + (i < 2 ? vec2(0.0) : vec2(0.25, -0.25));
		bild += min(textureLod(spiegel, clamp(uv + clamp(dx * o.x + dy * o.y, vec2(-0.004), vec2(0.004)), 0.001, 0.999), 0.0).rgb, vec3(1.15));
	}
	bild *= 0.25;
	float tief = -texture(hoehe, p / breit + 0.5).r;
	float ab = mix(1.0, 0.4, dunkel);
	vec3 grund = mix(vec3(0.060, 0.040, 0.034), vec3(0.016, 0.010, 0.026), smoothstep(0.0, 0.35, tief)) * ab;
	vec3 col = mix(grund, bild * vec3(0.90, 0.88, 0.95), clamp(0.30 + 0.75 * fres, 0.0, 1.0));
	// Wasserlinsen: lauter kleine runde Blaettchen, dicht am Ufer, in Schleiern auf dem Teich
	float feld = 0.62 * fbm2(p * vec2(0.9, 1.5) + 3.0, 4) + 0.38 * fbm2(p * 5.0, 3);
	float dichte = smoothstep(0.54, 0.72, feld + 0.20 * smoothstep(0.26, 0.02, tief)) * smoothstep(0.55, 0.15, tief + 0.25 * feld);
	vec4 l = linsen(p + g * 0.02, dichte, weit);
	col = mix(col, l.rgb * mix(1.0, 0.35, dunkel), l.a);
	// am Rand saugt der Torf das Wasser an: weicher, dunkler Saum statt einer Kante
	col = mix(col, vec3(0.038, 0.028, 0.030) * ab, smoothstep(0.020, 0.0, tief) * 0.75);
	ALBEDO = col;
}
