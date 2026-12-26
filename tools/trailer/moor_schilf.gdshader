shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Trailer Nr. 8: Halme aus Dreiecken. COLOR.r = Hoehe am Halm 0..1, COLOR.g = Kennzahl, COLOR.b = 1 am Rohrkolben, 0.5 am Wollgras;
// UV.x = quer ueber das Blatt 0..1, UV.y = Meter laengs.

#include "gemeinsam.gdshaderinc"

uniform vec3 jung = vec3(0.105, 0.120, 0.045);
uniform vec3 alt = vec3(0.300, 0.215, 0.130);
varying float art;
varying vec3 welt;

void vertex() {
	vec3 fuss = MODEL_MATRIX[3].xyz;
	art = h12(fuss.xz * 1.37);
	float b = COLOR.r * COLOR.r;
	float t = film_zeit;
	vec3 schub = vec3(0.9, 0.0, 0.3) * b * 0.045 * (sin(t * 0.8 + fuss.x * 0.3 + fuss.z * 0.2) + 0.4 * sin(t * 1.9 + COLOR.g * 20.0));
	VERTEX += inverse(mat3(MODEL_MATRIX)) * schub;
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// was unter Wasser steckt, sieht die gespiegelte Kamera nicht
	if (CAMERA_POSITION_WORLD.y < 0.0 && welt.y < 0.0) {
		discard;
	}
	float nr = fract(COLOR.g * 7.0 + art);
	float nah = smoothstep(9.0, 2.5, length(VERTEX));
	// fahle Halme, gruene Halme; zur Spitze hin trocken
	vec3 c = mix(jung, alt, clamp(0.55 * COLOR.r + 0.75 * nr - 0.12, 0.0, 1.0));
	c = mix(c, alt * vec3(0.72, 0.60, 0.58), smoothstep(0.72, 1.0, COLOR.r + 0.25 * nr));
	// Laengsadern und Flecken, helle Mittelrippe
	float adern = rau2(vec2(UV.x * 13.0 + nr * 50.0, UV.y * 1.4));
	float fleck = rau2(vec2(UV.x * 2.0 + nr * 90.0, UV.y * 17.0));
	c *= mix(1.0, (0.72 + 0.56 * adern) * (0.80 + 0.40 * fleck), nah);
	c *= 1.0 + 0.35 * nah * smoothstep(0.10, 0.0, abs(UV.x - 0.5));
	c *= mix(0.25, 1.0, smoothstep(0.0, 0.5, COLOR.r));
	float kolben = step(0.75, COLOR.b);
	float wolle = step(0.25, COLOR.b) * (1.0 - kolben);
	float samt = rau2(vec2(UV.x * 90.0, UV.y * 420.0)) * nah + 0.5 * (1.0 - nah);
	c = mix(c, vec3(0.105, 0.052, 0.030) * (0.60 + 0.75 * samt), kolben);
	c = mix(c, vec3(0.40, 0.365, 0.40) * (0.45 + 0.55 * UV.x), wolle);
	ALBEDO = c;
	BACKLIGHT = c * 0.9 * (1.0 - kolben);
	ROUGHNESS = mix(0.62, 0.95, kolben);
	SPECULAR = 0.25;
	// beide Seiten des Blatts bekommen dasselbe Licht
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
