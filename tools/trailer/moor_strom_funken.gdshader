shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 8: das Glitzern im Lichtstrom. UV = Ecke -1..1, COLOR = Zufall. Jeder Funke zieht mit und blitzt ab und zu kurz auf. Bei einem Brave
// (koerper.w > 0) kommen sie aus seinem Leib: UV2 = Stelle ringsum und Hoehe, von dort zieht der Strom sie hinein.

#include "moor_strom.gdshaderinc"

uniform vec4 koerper = vec4(0.0);      // Fuesse des Braves, w = 1
uniform float alter = 0.0;             // Zeit seit er sich aufloest (s)
varying float hell;
varying vec2 ecke;

void vertex() {
	vec4 z = COLOR;
	float s;
	vec3 p;
	float da = 1.0;
	float gross = 0.0050 + 0.0050 * z.z * z.z;
	if (koerper.w > 0.5) {
		float ab = 0.08 + 0.62 * UV2.y + 0.16 * z.x;      // die Fuesse zerfallen zuerst
		float t = (alter - ab) / 0.62;
		s = lang * clamp(t * t * (1.6 - 0.6 * t), 0.0, 1.0);
		vec3 von = koerper.xyz + vec3(cos(UV2.x * TAU), 0.0, sin(UV2.x * TAU)) * 0.20 * sqrt(z.w) + vec3(0.0, 0.10 + 1.60 * UV2.y + 0.25 * max(t, 0.0), 0.0);
		vec3 bei = strom_ort(s).xyz + strom_ort(s).w * 1.5 * (z.xyw * 2.0 - 1.0);
		p = mix(von, bei, smoothstep(0.0, 0.42, t));
		da = smoothstep(0.0, 0.05, t) * smoothstep(1.0, 0.86, t);
	} else {
		s = lang * fract(z.x + fluss / lang * (0.90 + 0.10 * floor(z.w * 2.0)));
		vec3 r = strom_richtung(s);
		vec3 n = strom_quer(s);
		n = normalize(n - r * dot(n, r));
		float w = z.y * TAU + s * 1.8 + film_zeit * (0.6 + z.w);
		p = strom_ort(s).xyz + (n * cos(w) + cross(r, n) * sin(w)) * strom_ort(s).w * (0.5 + 2.2 * z.w * z.w);
		gross *= 1.2 * min(strom_ort(s).w / 0.045, 1.0);
		da = smoothstep(kopf, kopf - 0.25, s) * smoothstep(lang, lang - 0.12, s) * smoothstep(0.25, 0.45, s);
		vec3 blick = normalize(p - CAMERA_POSITION_WORLD);
		da *= 1.0 - 0.8 * pow(abs(dot(r, blick)), 6.0);        // laengs gesehen draengen sie sich sonst
	}
	// kurzes Aufblitzen, dazwischen kaum zu sehen
	float takt = film_zeit * (0.9 + 1.1 * z.y) + z.z * 17.0;
	float blitz = exp(-pow((fract(takt) - 0.5) * 9.0, 2.0));
	hell = da * kraft * (0.16 + 1.25 * blitz);
	gross *= 0.75 + 0.9 * blitz;
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	float punkt = -v.z * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float breit = max(gross, punkt * 1.6) * 2.6;
	v.xy += UV * breit;
	ecke = UV;
	POSITION = hell > 0.004 ? PROJECTION_MATRIX * v : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	float r = length(ecke);
	float kern = exp(-r * r * 22.0);
	float hof = exp(-r * r * 4.5) * smoothstep(1.0, 0.6, r);
	float a = hell * (kern + 0.22 * hof);
	ALBEDO = mix(vec3(0.70, 0.35, 1.25), vec3(2.3, 2.0, 2.5), kern) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
