shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled, depth_draw_never;

// Trailer Nr. 7: klarer Morgenhimmel ueber dem Strand mit blauer Sonnenscheibe, Schoenwetterwolken und zwei blassen Nachbarwelten.

#include "gemeinsam.gdshaderinc"
#include "strand_himmel.gdshaderinc"

uniform sampler2D welt_a : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D welt_b : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 richtung_a = vec3(-0.20, 0.30, -0.93);
uniform vec3 richtung_b = vec3(0.62, 0.30, -0.72);
uniform vec2 breite = vec2(0.34, 0.22);      // Breite am Himmel (rad)
varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

vec3 ferne_welt(vec3 col, sampler2D bild, vec3 d, vec3 mitte, float breit, float klar) {
	vec3 m = normalize(mitte);
	vec3 r = normalize(cross(m, vec3(0.0, 1.0, 0.0)));
	vec3 o = cross(r, m);
	float t = dot(d, m);
	vec2 uv = vec2(dot(d, r), -dot(d, o) * 2.0) / max(t, 0.01) / breit + 0.5;
	if (t < 0.5 || clamp(uv, 0.0, 1.0) != uv) {
		return col;
	}
	vec4 b = textureGrad(bild, uv, vec2(0.0008, 0.0), vec2(0.0, 0.0008));
	vec3 ton = pow(b.rgb, vec3(1.0 / 2.2));
	return mix(col, mix(col, ton, 0.62) + 0.05, b.a * klar * mix(0.25, 1.0, smoothstep(0.95, 0.35, uv.y)));
}

void fragment() {
	vec3 d = normalize(dir);
	float w = sonnenabstand(d);
	vec3 col = himmel_grund(d, w);
	col = ferne_welt(col, welt_a, d, richtung_a, breite.x, 0.52);
	col = ferne_welt(col, welt_b, d, richtung_b, breite.y, 0.55);
	// die Sonne: blaue Scheibe, innen gewirbelt, mit hellem Rand
	float rau = fbm3(d * 34.0 + 1.6 * vec3(rau3(d * 27.0), rau3(d.yzx * 25.0 + 5.0), rau3(d.zxy * 29.0 + 9.0)) + film_zeit * 0.01, 5);
	float r = w / groesse;
	vec3 ball = mix(vec3(0.13, 0.42, 0.96), vec3(0.26, 0.62, 1.03), smoothstep(0.25, 0.75, rau));
	ball = mix(ball, vec3(0.62, 0.88, 1.08), smoothstep(0.80, 1.0, r) * 0.75);
	col = mix(col, ball, 1.0 - smoothstep(groesse - 0.004, groesse + 0.003, w));
	vec4 c = himmel_wolken(d);
	col = mix(col, c.rgb, c.a * mix(0.55, 1.0, smoothstep(0.75, 1.15, r)));
	col = mix(vec3(0.72, 0.90, 0.97), col, smoothstep(-0.01, 0.035, d.y));
	ALBEDO = zu_licht(gewitter_farbe(d, col, 5));
}
