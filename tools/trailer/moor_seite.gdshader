shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Trailer Nr. 8: Papier im Buch der Fuchsmagierin. seiten = drei Doppelseiten untereinander, Deckkraft = was glueht. UV.x = 0 im Falz .. 1 am Rand,
// UV.y = 0 oben .. 1 unten, UV2 = Doppelseite der Oberseite (rechte Haelfte) und der Rueckseite (linke Haelfte). schnitt: die Schnittkanten des Blocks.

#include "gemeinsam.gdshaderinc"

uniform sampler2D seiten : source_color, filter_linear_mipmap, repeat_disable;
uniform float schnitt = 0.0;
uniform float links = 0.0;             // 1: die linke Haelfte liegt oben (ruhender Block links)
uniform float kraft = 0.0;             // 0 .. 1 die Zeichen gluehen
uniform float hauch = 0.0;             // wenig Licht auf den Seiten, solange sie liest
uniform vec3 glut_farbe = vec3(0.62, 0.20, 1.0);

void fragment() {
	if (schnitt > 0.5) {
		float lage = 0.6 * rau2(vec2(UV.x * 5.0, UV.y * 1100.0)) + 0.4 * rau2(vec2(UV.x * 22.0, UV.y * 420.0 + 7.0));
		ALBEDO = vec3(0.60, 0.50, 0.34) * (0.45 + 0.75 * lage);
		EMISSION = glut_farbe * kraft * 0.10 * lage;
		ROUGHNESS = 0.95;
		SPECULAR = 0.1;
	} else {
		bool rechts = links < 0.5 && FRONT_FACING;
		float seite = rechts ? 0.5 + 0.5 * UV.x : 0.5 - 0.5 * UV.x;
		float nr = floor((rechts ? UV2.x : UV2.y) + 0.5);
		vec4 t = texture(seiten, vec2(seite, (nr + clamp(UV.y, 0.002, 0.998)) / 3.0));
		// das Leuchten laeuft vom Falz nach aussen und atmet
		float welle = smoothstep(0.0, 0.45, kraft * 1.45 - UV.x);
		float atem = 0.80 + 0.35 * rau2(vec2(UV.x * 2.0 - film_zeit * 1.6, UV.y * 2.5 + film_zeit * 0.7));
		float hof = textureLod(seiten, vec2(seite, (nr + clamp(UV.y, 0.03, 0.97)) / 3.0), 4.6).a;
		ALBEDO = t.rgb * (1.0 - 0.50 * welle);          // das Papier tritt hinter die Schrift zurueck
		BACKLIGHT = vec3(0.34, 0.27, 0.22) * (1.0 - 0.6 * t.a) * (1.0 - 0.6 * welle);
		EMISSION = t.rgb * vec3(0.55, 0.42, 0.62) * hauch + glut_farbe * welle * atem * (4.2 * t.a + 1.0 * hof + 0.05);
		ROUGHNESS = 0.9;
		SPECULAR = 0.15;
	}
}
