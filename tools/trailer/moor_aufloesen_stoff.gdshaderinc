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
varying vec3 ort;

void vertex() {
	ort = VERTEX;
	UV *= uv_mal;
}

void fragment() {
	float stand = moor_stand(fort);
	float rest = 1.0;
	if (fort > 0.0) {
		rest = moor_schwelle(ort) + 0.05 * (rau3(ort * 85.0) - 0.5) - stand;
		if (rest < 0.0) {
			discard;
		}
	}
	vec3 c = farbe.rgb * texture(bild, UV).rgb * mix(vec3(1.0), COLOR.rgb, punktfarbe);
	ROUGHNESS = rau * texture(bild_rau, UV).g;
	METALLIC = metall;
#ifdef MIT_NORMAL
	NORMAL_MAP = texture(bild_normal, UV).rgb;
	NORMAL_MAP_DEPTH = normal_stark;
#endif
	ALBEDO = c;
	if (fort > 0.0) {
		float an = smoothstep(0.0, 0.18, fort);
		float saum = exp(-rest * 30.0);                          // gluehender Rand
		float nah = exp(-rest * 5.5);                            // Licht, das im Koerper heraufsteigt
		float kante = pow(1.0 - abs(clamp(dot(NORMAL, VIEW), -1.0, 1.0)), 2.0);
		float ader = smoothstep(0.10, 0.0, abs(fbm3(ort * 9.0 + 7.0, 3) / 0.875 - 0.5)) * smoothstep(0.55, 0.05, rest);
		vec3 glut = vec3(0.50, 0.15, 1.0) * (0.75 * nah + 0.55 * kante * (0.35 + nah) + 0.8 * ader * nah);
		glut += vec3(1.55, 1.05, 2.1) * saum;
		glut += c * vec3(0.8, 0.5, 1.3) * nah * 0.8;             // die Haut leuchtet durch
		if (!FRONT_FACING) {
			glut = vec3(0.62, 0.26, 1.15) * (0.45 + 0.9 * nah) + vec3(1.2, 0.8, 1.7) * saum;
		}
		ALBEDO = c * (1.0 - 0.75 * nah * an);
		EMISSION = glut * an;
	}
}
