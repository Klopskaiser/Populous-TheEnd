shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: Rauch von brennendem Stroh und verpuffendem Feuer am hellen Tag. INSTANCE_CUSTOM: x Deckung, y Eigenart, z Drehung,
// w Glut von unten. COLOR.rgb Ton im Schatten.

#include "gemeinsam.gdshaderinc"

uniform vec3 sonne = vec3(0.34, 0.33, 0.34);
uniform vec2 von = vec2(-0.75, 0.65);     // Seite der Sonne im Bild
uniform float tag = 1.0;                  // Regler: dunkler, wenn der Sturm aufzieht
uniform float riss = 0.0;                 // Sturm: die Ballen werden loechrig und fasrig
uniform sampler2D tiefe : hint_depth_texture, filter_nearest;
varying flat vec4 art;
varying flat vec3 ton;

void vertex() {
	art = INSTANCE_CUSTOM;
	ton = COLOR.rgb;
	float g = length(MODEL_MATRIX[1].xyz);
	vec3 m = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(m + vec3(VERTEX.xy * g, 0.0), 1.0);
	VERTEX = m;
}

float ballung(vec2 p) {
	float s = 0.0;
	float a = 0.55;
	vec2 weg = vec2(0.0, film_zeit * 0.20);
	for (int i = 0; i < 4; i++) {
		float r = rau2(p + weg) * 2.0 - 1.0;
		s += a * (1.0 - sqrt(r * r + 0.012));
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + 11.3;
		weg *= 1.4;
		a *= 0.45;
	}
	return s;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	mat2 r = mat2(vec2(cos(art.z), sin(art.z)), vec2(-sin(art.z), cos(art.z)));
	vec2 q = r * p * 1.25 + art.y * 13.7;
	float n = ballung(q);
	float nx = ballung(q + r * vec2(0.13, 0.0));
	float ny = ballung(q + r * vec2(0.0, 0.13));
	float rund = length(p);
	float a = smoothstep(0.10 + 0.20 * riss, 0.62 + 0.12 * riss, n * (1.05 + 0.25 * riss) + 0.42 - rund * 1.10) * smoothstep(1.0, 0.65, rund);
	vec2 k = vec2(n - nx, n - ny) * 2.4 + p * 0.80;      // UV.y laeuft nach unten
	float seite = clamp(0.35 + dot(k, vec2(von.x, -von.y)) * 0.75, 0.0, 1.0);
	float unten = clamp(0.2 + k.y * 0.8, 0.0, 1.0);
	float z = texture(tiefe, SCREEN_UV).r;
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float ab = -w.z / w.w + VERTEX.z;
	ALBEDO = (ton * (0.7 + 0.5 * n) + sonne * seite * seite) * tag + vec3(1.1, 0.26, 0.03) * art.w * unten * unten;
	ALPHA = a * art.x * clamp(ab / 0.7 + 0.3, 0.0, 1.0) * smoothstep(0.3, 1.5, -VERTEX.z);
}
