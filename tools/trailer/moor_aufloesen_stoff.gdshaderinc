// Trailer Nr. 8: ein Brave, der sich in Licht aufloest. Bei fort = 0 sieht er aus wie sein eigenes Material (Farbe, Punktfarbe, Texturen).
// MIT_NORMAL nur fuer Netze mit Tangenten, sonst gibt es am Haar schwarze Punkte.
#include "moor_aufloesen.gdshaderinc"

uniform vec4 farbe : source_color = vec4(1.0);
uniform sampler2D bild : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bild_rau : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
#ifdef MIT_NORMAL
uniform sampler2D bild_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_stark = 0.0;
#endif
uniform vec2 uv_mal = vec2(1.0);
uniform float punktfarbe = 0.0;
uniform float metall = 0.0;
uniform float rau = 1.0;
uniform float fort = 0.0;
uniform float straehnen = 0.0;     // 1: Haar; seine Rueckseiten sind keine Innenseite des Koerpers und gluehen nicht von selbst
uniform vec3 zug = vec3(0.0);      // Richtung zur Kugel des Schreins (in der Figur): dorthin zieht es ihn, kurz bevor eine Stelle vergeht
varying vec3 ort;

void vertex() {
	ort = VERTEX;
	UV *= uv_mal;
	if (fort > 0.0) {
		float rest = moor_schwelle(ort) - moor_stand(fort);
		VERTEX += zug * 0.26 * pow(smoothstep(0.24, -0.18, rest), 2.0) * smoothstep(0.05, 0.4, fort);
	}
}

void fragment() {
	if (!(dot(NORMAL, NORMAL) > 0.5)) {                         // Haare ohne gueltige Normale gaben schwarze Punkte
		NORMAL = VIEW;
	}
	NORMAL = normalize(mix(NORMAL, VIEW, 0.6 * straehnen));     // duenne Straehnen flimmern sonst in der Ferne
	float stand = moor_stand(fort);
	float rest = 1.0;
	if (fort > 0.0) {
		rest = moor_schwelle(ort) + moor_korn(ort) - stand;
		if (rest < 0.0) {
			discard;
		}
	}
	vec3 c = farbe.rgb * texture(bild, UV).rgb * mix(vec3(1.0), clamp(COLOR.rgb, 0.0, 1.0), punktfarbe);      // am Rand der Dreiecke auch unter 0
	ROUGHNESS = clamp(rau * texture(bild_rau, UV).g, 0.05, 1.0);
	SPECULAR = mix(0.5, 0.1, straehnen);
	METALLIC = metall;
#ifdef MIT_NORMAL
	NORMAL_MAP = texture(bild_normal, UV).rgb;
	NORMAL_MAP_DEPTH = normal_stark;
#endif
	ALBEDO = c;
	if (fort > 0.0) {
		float an = smoothstep(0.0, 0.18, fort);
		float saum = exp(-rest * 40.0);                          // was gerade vergeht, glueht kurz auf
		float nah = exp(-rest * mix(5.5, mix(5.5, 1.6, smoothstep(0.35, 0.68, fort)), straehnen));                            // Licht, das im Koerper heraufsteigt
		float kante = pow(1.0 - abs(clamp(dot(NORMAL, VIEW), -1.0, 1.0)), 2.0);
		float ader = smoothstep(0.10, 0.0, abs(fbm3(ort * 9.0 + 7.0, 3) / 0.875 - 0.5)) * smoothstep(0.55, 0.05, rest);
		vec3 glut = vec3(0.50, 0.15, 1.0) * (0.75 * nah + 0.75 * kante * nah + 0.8 * ader * nah);
		glut += vec3(0.55, 0.24, 1.20) * saum;
		glut += c * vec3(0.6, 0.35, 1.2) * nah * 0.5;             // die Haut leuchtet durch
		if (!FRONT_FACING && straehnen < 0.5) {
			glut = vec3(0.46, 0.15, 1.0) * (0.30 + 0.45 * nah) + vec3(0.35, 0.14, 0.85) * saum;
		}
		glut *= mix(vec3(1.0), vec3(0.60, 0.36, 0.74), smoothstep(0.72, 0.94, fort));    // der Kopf bleibt nicht als weisse Kugel stehen
		ALBEDO = c * mix(vec3(1.0), vec3(0.16, 0.08, 0.26), min(1.6 * nah, 1.0) * an);
		EMISSION = glut * an;
	}
}
