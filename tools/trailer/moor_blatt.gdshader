shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, fog_disabled;

// Trailer Nr. 8: Seerosenblaetter und Blueten auf dem Teich. UV = Lage auf dem Blatt -1..1 (Blatt), COLOR.b = 1 an der Bluete, COLOR.r = Kennzahl.

#include "gemeinsam.gdshaderinc"

varying float art;

void vertex() {
	art = h12(MODEL_MATRIX[3].xz * 3.7);
	VERTEX.y += 0.0015 * sin(film_zeit * 0.9 + art * 30.0);
}

void fragment() {
	float r = length(UV);
	float w = atan(UV.y, UV.x);
	float ader = smoothstep(0.10, 0.0, abs(fract(w / TAU * 17.0) - 0.5) * (0.4 + r)) * smoothstep(1.0, 0.2, r);
	float fleck = fbm2(UV * 3.5 + art * 40.0, 4);
	vec3 c = mix(vec3(0.040, 0.056, 0.036), vec3(0.088, 0.074, 0.052), smoothstep(0.35, 0.75, fleck + 0.35 * art - 0.1));
	c = mix(c, vec3(0.150, 0.055, 0.070), smoothstep(0.80, 1.0, r) * 0.75);
	c = mix(c, c * 1.6, ader * 0.6);
	c = mix(c, mix(vec3(0.21, 0.105, 0.23), vec3(0.40, 0.33, 0.43), UV.x * UV.x), COLOR.b);
	ALBEDO = c;
	BACKLIGHT = c * 0.5 * COLOR.b;
	ROUGHNESS = mix(0.55, 0.7, COLOR.b);          // glatter waeren die Blaetter im Gegenlicht weisse Scheiben
	SPECULAR = 0.10;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
