shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// Trailer: Oberseite einer grossen Scheibenwelt. Farbe, Relief und Wolken sind gemalt (welten_malen.py);
// hier kommen Sonnenlicht, Glanz auf dem Meer, Wolkenschatten und der Dunst der Luft dazu.

#include "gemeinsam.gdshaderinc"

uniform sampler2D farbe : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D form : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wolken : filter_linear_mipmap, repeat_disable;
uniform vec3 luft : source_color = vec3(0.35, 0.6, 1.0);
uniform vec3 licht = vec3(0.8, 0.6, 0.05);
uniform float relief = 0.30;
uniform float glut = 0.0;
uniform float ziehen = 0.0;

varying vec2 ort;
varying vec3 welt;

void vertex() {
	ort = VERTEX.xz / 6.0;
	VERTEX.y += textureLod(form, ort * 0.5 + 0.5, 1.0).b * relief;
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = ort * 0.5 + 0.5;
	vec4 f = texture(farbe, uv);
	vec3 g = texture(form, uv).rgb;
	mat3 lage = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	vec2 s = (g.rg - 0.502) * 2.0;
	vec3 oben = lage[1];
	vec3 n = normalize(lage * vec3(s.x * 1.5, 1.0, s.y * 1.5));
	vec3 l = normalize(licht);
	vec3 blick = normalize(CAMERA_POSITION_WORLD - welt);
	// Aus der Naehe feine Zeichnung, damit die Karte nicht verschwimmt.
	float nah = smoothstep(14.0, 4.0, length(CAMERA_POSITION_WORLD - welt));
	vec3 col = f.rgb * (1.0 + nah * 0.7 * (fbm2(ort * 260.0, 4) - 0.47) * (1.0 - f.a));
	float hell = max(dot(n, l), 0.0);
	vec3 lokal = transpose(lage) * l;
	float schatten = texture(wolken, uv + lokal.xz / max(lokal.y, 0.2) * 0.022 + vec2(ziehen, 0.0)).r;
	float sonne = hell * (1.0 - 0.62 * schatten);
	vec3 bild = col * (sonne * vec3(1.0, 1.02, 1.08) * 2.35 + vec3(0.13, 0.18, 0.32));
	float welle = fbm2(ort * 90.0 + film_zeit * 0.05, 3) - 0.45;
	vec3 wn = normalize(oben + lage[0] * welle * 0.10 + lage[2] * welle * 0.07);
	float glanz = pow(max(dot(reflect(-l, wn), blick), 0.0), 26.0) * 0.55 + pow(max(dot(reflect(-l, wn), blick), 0.0), 4.0) * 0.10;
	bild += vec3(0.65, 0.82, 1.0) * glanz * f.a * (1.0 - schatten) * (1.0 - glut);
	bild = mix(bild, col * 1.9, glut * f.a * (0.75 + 0.5 * fbm2(ort * 30.0 + film_zeit * 0.02, 4)));
	// Luft: am flachen Rand der Scheibe dichter als im Blick von oben.
	float dunst = 1.0 - exp(-0.075 / max(dot(blick, oben), 0.05));
	bild = mix(bild, luft * 0.55 * (0.35 + 0.65 * max(dot(oben, l), 0.0)), clamp(dunst, 0.0, 0.55));
	// Gischt an der Kante
	float kante = smoothstep(0.965, 0.998, length(ort) + 0.012 * (fbm2(ort * 60.0 + film_zeit * 0.1, 3) - 0.5));
	bild = mix(bild, mix(vec3(0.80, 0.90, 1.0), vec3(1.0, 0.45, 0.10), glut), kante * f.a * 0.7);
	ALBEDO = bild;
}
