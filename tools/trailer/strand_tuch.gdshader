shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

// Trailer Nr. 7: gelbe Tuecher (Stammesfarbe der Drachenmaid) an Strohpuppen und Panzerattrappe. UV.y 0 = fest, 1 = loser Saum.
// `gebiss` malt Augen und Zaehne darauf, `brand` frisst es vom Saum her weg.

#include "gemeinsam.gdshaderinc"

uniform vec3 farbe = vec3(0.95, 0.56, 0.004);
uniform float gebiss = 0.0;
uniform float brand = 0.0;
uniform float eigen = 0.0;
uniform float schlag = 0.10;      // Ausschlag (m) am Saum
uniform vec3 weht = vec3(0.6, 0.0, -0.4);       // Wind im Raum des Netzes

void vertex() {
	float lose = pow(max(UV.y, 0.0), 1.4);
	float t = film_zeit * 4.6 + eigen;
	float w = sin(t - UV.y * 4.2 + UV.x * 2.4) + 0.45 * sin(t * 1.9 - UV.y * 8.0 - UV.x * 3.0);
	VERTEX += (NORMAL * w + weht * (0.7 + 0.3 * sin(t * 0.37))) * schlag * lose;
	NORMAL = normalize(NORMAL + vec3(0.0, 0.5, 0.0) * cos(t - UV.y * 4.2 + UV.x * 2.4) * lose * min(schlag * 5.0, 1.0));
}

void fragment() {
	vec2 p = UV;
	float n = fbm2(p * 5.0 + eigen, 3);
	float weg = brand * 1.35 - n * 0.55 - (1.0 - p.y) * 0.35;
	if (weg > 0.12) {
		discard;
	}
	vec3 f = farbe * (0.82 + 0.25 * rau2(p * vec2(60.0, 9.0)) + 0.10 * rau2(p * 7.0));
	if (gebiss > 0.5) {
		// Maul mit zwei Reihen Zacken, darueber zwei schraege Augen: mit dem Pinsel gemalt
		vec2 q = vec2(abs(p.x - 0.5) * 2.0, p.y) + (vec2(rau2(p * 9.0), rau2(p * 9.0 + 7.0)) - 0.5) * 0.035;
		float oben = 0.40 + 0.16 * q.x * q.x - 0.10 * q.x;
		float unten = 0.93 - 0.20 * q.x * q.x;
		float maul = step(q.x, 0.90) * smoothstep(oben - 0.01, oben + 0.01, q.y) * (1.0 - smoothstep(unten - 0.01, unten + 0.01, q.y));
		float zacke = abs(fract(q.x * 3.5 + 0.25) * 2.0 - 1.0);
		float hoch = unten - oben;
		float zahn = max(1.0 - smoothstep(-0.01, 0.01, q.y - oben - hoch * 0.52 * zacke), smoothstep(-0.01, 0.01, q.y - unten + hoch * 0.46 * (1.0 - zacke)));
		f = mix(f, mix(vec3(0.17, 0.012, 0.010), vec3(0.88, 0.82, 0.62), zahn), maul);
		vec2 a = q - vec2(0.50, 0.20);
		float auge = 1.0 - smoothstep(0.95, 1.05, length(vec2(a.x, a.y * 1.6 + a.x * 0.55) / vec2(0.25, 0.125)));
		f = mix(f, vec3(0.05, 0.02, 0.02), auge);
	}
	f = mix(f, vec3(0.03, 0.02, 0.015), smoothstep(-0.12, 0.06, weg) * step(0.004, brand));
	ALBEDO = f;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = f * 0.7;
	ROUGHNESS = 0.9;
	// das Tuch steht mit dem Ruecken zur Sonne: etwas Eigenlicht haelt das Gelb als Stammesfarbe lesbar
	EMISSION = f * 0.20 + vec3(3.0, 0.7, 0.06) * smoothstep(0.02, 0.10, weg) * step(0.004, brand);
}
