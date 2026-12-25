shader_type spatial;
render_mode cull_disabled;

// Trailer Nr. 7: Tuch der Standarte im Hain (strand_predigt.gd). UV.y = 0 an der Querstange, 1 am Saum. Weht nach film_zeit.
#include "gemeinsam.gdshaderinc"

uniform vec3 farbe : source_color = vec3(0.16, 0.56, 0.20);
uniform vec3 gold : source_color = vec3(0.86, 0.66, 0.26);
uniform float eigen = 0.0;
uniform float wind = 1.0;

void vertex() {
	float a = UV.y;
	float w = film_zeit * 2.6 + eigen - a * 3.2 + UV.x * 1.4;
	float boe = 0.65 + 0.35 * sin(film_zeit * 0.9 + eigen);
	VERTEX.z += wind * a * a * (0.10 * boe + 0.075 * sin(w) + 0.022 * sin(w * 2.3 + 1.0));
	NORMAL = normalize(vec3(0.25 * cos(w), 0.45 * wind * a * cos(w), 1.0));
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, UV.y);
	float saum = max(step(0.86, abs(p.x)), step(0.955, p.y));
	// Zeichen: Spross in der Sonne wie im Buch
	vec2 q = vec2(p.x, (p.y - 0.42) * 2.6);
	float r = length(q);
	float zeichen = step(abs(r - 0.52), 0.085) + step(abs(q.x), 0.05) * step(abs(q.y), 0.40);
	zeichen += step(length(vec2(abs(q.x) - 0.20, q.y + 0.10) * mat2(vec2(0.8, 0.6), vec2(-1.2, 1.6))), 0.17);
	float g = clamp(saum + zeichen, 0.0, 1.0);
	ALBEDO = mix(farbe, gold, g) * 0.72 * (0.80 + 0.34 * rau2(UV * vec2(26.0, 60.0)));
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	BACKLIGHT = mix(farbe, gold, g) * 0.22;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
