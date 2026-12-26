shader_type spatial;
render_mode diffuse_burley, specular_disabled;

// Trailer Nr. 8: Augapfel der Fuchsmagierin, ganz gerechnet: der Sehstrahl trifft die Kugel, bricht an der Hornhaut und faellt auf die Iris dahinter.
// Bernstein oder leuchtend Blau (`blau`), senkrechte Schlitzpupille, strahlige Fasern, weicher dunkler Rand, Schatten der Lider, feuchter Glanz.

#include "gemeinsam.gdshaderinc"
#include "moor_auge.gdshaderinc"

uniform vec3 mitte[2];                 // je Auge in der Welt (links, rechts)
uniform vec3 iris_vorn[2];
uniform vec3 iris_hoch[2];
uniform vec3 lid_quer[2];              // Achsen der Lidoeffnung in der Welt (AUGE_QUER ..)
uniform vec3 lid_hoch[2];
uniform float lid_auf = 30.0;          // so weit steht das Oberlid ueber der Naht (Grad)
uniform float schraeg = 0.0;           // Neigung des Oberlids (Bogenmass)
uniform float woelbt = 0.0;             // 0..1: das Oberlid folgt lidbogen() statt der geraden Kante
uniform float bogen_hoch = 0.7;
uniform float blau = 0.0;
uniform float kraft = 0.0;             // inneres Leuchten
uniform float eng = 0.0;               // 0..1: die Pupille zieht sich zusammen
uniform float strom = 0.0;             // so weit sind die Fasern nach aussen gewandert (Halbmesser der Iris)
uniform float glut = 0.0;              // 0..1: aus der Pupille quillt das Zielblau und laeuft laengs der Fasern nach aussen, bis alles ZIEL ist
varying vec3 ort;

const float GROSS = 0.80;              // Halbmesser der Iris (Augapfel = 1)
const vec3 ZIEL = vec3(0.0297, 0.2341, 1.2207);      // nach Tonwerten und Farbkorrektur (moor.gd) sRGB (31, 150, 255), damit beginnt Nr. 9

void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	int i = distance(ort, mitte[0]) < distance(ort, mitte[1]) ? 0 : 1;
	float radius = AUGE_R * KOPF_MASS;
	vec3 von = (CAMERA_POSITION_WORLD - mitte[i]) / radius;
	vec3 r = normalize(ort - CAMERA_POSITION_WORLD);
	float b = dot(von, r);
	vec3 naechst = von - r * b;
	float d2 = min(dot(naechst, naechst), 0.9999);
	vec3 n = naechst - r * sqrt(1.0 - d2);
	vec3 vorn = iris_vorn[i];
	vec3 quer = normalize(cross(iris_hoch[i], vorn));
	vec3 hoch = cross(vorn, quer);
	vec3 e = vec3(dot(n, quer), dot(n, hoch), dot(n, vorn));
	vec3 t = refract(r, n, 1.0 / 1.30);
	t = vec3(dot(t, quer), dot(t, hoch), dot(t, vorn));
	float tief = sqrt(1.0 - GROSS * GROSS);
	vec2 q = e.xy;
	if (e.z > tief && t.z < -0.05) {
		q += t.xy * (e.z - tief) / -t.z;
	}
	float rad = length(q) / GROSS;
	vec2 ri = q / max(length(q), 1e-4);
	float punkt = length(fwidth(q));

	// Pupille: Schlitz mit spitzen Enden
	vec2 halb = vec2(0.150 * mix(1.0, 0.50, eng), 0.60);
	float bogen = 1.0 - q.y * q.y / (halb.y * halb.y);
	float pup = (abs(q.x) - halb.x * bogen) / sqrt(1.0 + pow(2.0 * halb.x * q.y / (halb.y * halb.y), 2.0));
	float innen = clamp(pup / max(GROSS - halb.x, 0.01), 0.0, 1.0);              // 0 am Schlitz .. 1 am Rand
	// Fasern laufen strahlig vom Schlitz zum Rand
	float well = rau2(q * 9.0 + 3.0) - 0.5;
	vec2 w = ri + vec2(-ri.y, ri.x) * well * 0.02;
	float fein = clamp(0.010 / max(punkt, 1e-5), 0.0, 1.0);
	float lauf = rad - strom;
	float f1 = fbm2(w * 11.0 + vec2(lauf * 1.1, 4.0), 2) / 0.75;
	float f2 = rau2(w * 38.0 + vec2(lauf * 1.6, 9.0));
	float f3 = rau2(w * 95.0 + vec2(lauf * 2.0, 21.0)) * fein + 0.5 * (1.0 - fein);
	float faser = clamp(0.5 + 1.0 * (f1 - 0.5) + 0.75 * (f2 - 0.5) + 0.60 * (f3 - 0.5), 0.0, 1.0);
	// ganz nah kommen feinste Fasern dazu
	float fein2 = smoothstep(0.0018, 0.0007, punkt);
	faser = clamp(faser + 0.45 * fein2 * (rau2(w * 240.0 + vec2(lauf * 3.0, 77.0)) - 0.5), 0.0, 1.0);
	float strahl = pow(1.0 - abs(2.0 * rau2(w * 26.0 + vec2(lauf * 0.9, 40.0)) - 1.0), 3.0);          // einzelne helle Fasern
	float krause = smoothstep(0.10, 0.17, innen + 0.05 * (f1 - 0.5)) * smoothstep(0.34, 0.19, innen + 0.10 * (f2 - 0.5));
	krause = mix(krause, 0.75 * smoothstep(0.0, 0.22, innen) * smoothstep(0.75, 0.15, innen + 0.25 * (f2 - 0.5)), eng);          // ganz nah ohne Kante
	float grube = smoothstep(0.62, 0.80, rau2(w * 7.0 + vec2(lauf * 5.0, 60.0))) * smoothstep(0.25, 0.4, rad) * smoothstep(0.85, 0.7, rad) * (1.0 - 0.85 * eng);

	float ring = smoothstep(0.70, 0.99, rad + 0.10 * (faser - 0.5));             // dunkler Rand der Iris
	vec3 gold = mix(vec3(0.62, 0.22, 0.012), vec3(1.0, 0.56, 0.05), faser);
	gold = mix(gold, vec3(1.0, 0.72, 0.16), 0.55 * krause + 0.35 * strahl);
	gold *= 1.0 - 0.45 * grube;
	gold = mix(gold, vec3(0.13, 0.030, 0.004), ring * 0.92);
	vec3 kalt = mix(vec3(0.004, 0.075, 0.46), vec3(0.012, 0.33, 1.0), faser);
	kalt = mix(kalt, vec3(0.07, 0.62, 1.05), 0.60 * krause + 0.55 * strahl * smoothstep(1.0, 0.5, rad));
	kalt *= 1.0 - 0.55 * grube;
	kalt = mix(kalt, vec3(0.001, 0.012, 0.085), ring * 0.94);
	vec3 iris = mix(gold, kalt, blau);
	float weich = max(0.012, punkt * 1.2);
	float schlitz = smoothstep(-weich, weich, pup);
	float im_loch = clamp(-pup / halb.x, 0.0, 1.0);
	vec3 loch = mix(vec3(0.002), vec3(0.002, 0.030, 0.13) * (1.0 + 2.0 * smoothstep(1.0, 0.0, im_loch)), blau * 0.55);
	iris = mix(loch, iris, schlitz);
	// Das Zielblau: in der Pupille waechst es in feinen Faeden vom Rand zur Mitte, in der Iris laeuft es Faser um Faser nach aussen
	float faden = rau2(vec2(q.y * 13.0, abs(q.x) * 4.0 + strom * 4.0));
	float quillt = mix(0.10 + 0.50 * smoothstep(0.0, 1.0, im_loch) + 0.22 * (1.0 - faden), 0.95 * innen + 0.80 * (1.0 - faser) - 0.15 * strahl, schlitz);
	float voll = smoothstep(0.0, 1.0, (glut * 2.35 - quillt) / 1.20);
	float aussen = smoothstep(0.93, 1.05, rad);
	vec3 weiss = mix(vec3(0.050, 0.018, 0.010), vec3(0.006, 0.016, 0.050), blau);
	vec3 col = mix(iris, weiss, aussen);

	// die Lider werfen einen weichen Schatten auf den Augapfel
	vec2 l = vec2(dot(n, lid_quer[i]), dot(n, lid_hoch[i])) * AUGE_R;
	vec2 lg = vec2(l.x * cos(schraeg) + l.y * sin(schraeg), l.y * cos(schraeg) - l.x * sin(schraeg));
	float unter = degrees(atan(naht(lg.x), AUGE_R * 0.9)) + lid_auf - degrees(asin(clamp(lg.y / sqrt(max(AUGE_R * AUGE_R - lg.x * lg.x, 1e-9)), -1.0, 1.0)));
	unter = mix(unter, lidbogen(l.x, bogen_hoch, AUGE_R + 0.0018) - degrees(asin(clamp(l.y / sqrt(max(AUGE_R * AUGE_R - l.x * l.x, 1e-9)), -1.0, 1.0))), woelbt);
	float rand = -mandel(l);
	float saum = mix(smoothstep(0.0, 15.0, unter), pow(smoothstep(-2.0, 25.0, unter), 1.6), woelbt);
	float schatten = mix(mix(0.10, 0.035, woelbt), 1.0, saum) * mix(0.18, 1.0, smoothstep(0.0, 0.0026, rand));
	schatten *= smoothstep(0.02, 0.42, -dot(r, n));                               // zum Rand der Kugel hin weich dunkel

	// feuchter Glanz: ein Fenster aus Licht oben, ein schwacher Gegenschein unten, Himmel am Rand
	vec3 s = reflect(r, n);
	vec3 oben = normalize(vec3(-0.16, 0.46, 0.87));
	float glanz = smoothstep(0.984, 0.994, dot(s, oben));
	// im Schlussblick sitzt das Fenster fest auf dem Auge, in beiden Augen auf derselben Seite der Pupille; geht das Lid erst auf, sitzt es tiefer,
	// damit es vom ersten Spalt an zu sehen ist
	float seite = i == 0 ? 1.0 : -1.0;
	vec2 platz = vec2(dot(vorn, lid_quer[i]) - 0.150 * seite, dot(vorn, lid_hoch[i]) + 0.150);
	float unten = naht(platz.x * AUGE_R) / AUGE_R;
	float kante = sin(radians(lidbogen(platz.x * AUGE_R, bogen_hoch, AUGE_R + 0.0018)));
	kante = mix(unten, kante, woelbt);
	platz.y = min(platz.y, mix(unten, kante, 0.62));
	vec2 fenster = (l / AUGE_R - platz) * vec2(seite, 1.0);
	fenster = vec2(fenster.x * 0.92 + fenster.y * 0.38, fenster.y * 0.92 - fenster.x * 0.38) / vec2(0.053, 0.078);      // laenglich, steht schraeg
	glanz = mix(glanz, 0.50 * smoothstep(1.35, 0.05, length(fenster)), smoothstep(0.0, 0.15, woelbt));
	glanz *= 0.80 + 0.20 * rau3(n * 30.0);
	float gegen = smoothstep(0.93, 1.0, dot(s, normalize(vec3(0.55, -0.45, 0.75)))) * 0.10 * (1.0 - smoothstep(0.0, 0.3, woelbt));
	float fresnel = 0.02 + 0.22 * pow(1.0 - clamp(-dot(r, n), 0.0, 1.0), 4.0);
	vec3 himmel = vec3(0.42, 0.34, 0.62) * smoothstep(-0.2, 0.8, s.y);
	float nass = smoothstep(0.00050, 0.00015, abs(rand - 0.0005)) * smoothstep(0.0, -0.002, l.y);
	vec3 licht = mix(vec3(0.95, 0.96, 1.0), vec3(0.15, 0.62, 1.15), smoothstep(0.0, 0.25, glut)) * glanz * 1.7 * (1.0 - smoothstep(0.03, 0.45, glut)) * mix(smoothstep(1.0, 8.0, unter), smoothstep(0.0, 2.0, unter), smoothstep(0.0, 0.15, woelbt)) + vec3(0.55, 0.60, 1.0) * gegen + himmel * fresnel * schatten + vec3(0.05, 0.06, 0.11) * nass;

	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col * schatten * mix(0.42, 0.15, kraft) * (1.0 - voll);
	float leuchtet = mix(0.50, 0.85 + 0.75 * smoothstep(0.75, 0.2, innen), kraft);
	EMISSION = mix(col * schatten * leuchtet + licht, ZIEL, voll);
	ROUGHNESS = 0.5;
}
