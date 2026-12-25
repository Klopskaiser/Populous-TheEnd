shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Trailer Nr. 6: schwarzer Basalt am Glutpfad (glut_bauen.py). Maske: r Strasse und Platz, g Lava am Berg, b Naehe zur Lava.

#include "gemeinsam.gdshaderinc"

uniform sampler2D hoehe : filter_linear, repeat_disable;
uniform sampler2D maske : filter_linear_mipmap, repeat_disable;
uniform sampler2D fels : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float breit = 2560.0;
uniform float mitte_z = -350.0;
varying vec3 welt;

vec2 karte(vec2 p) {
	return vec2(p.x / breit, (p.y - mitte_z) / breit) + 0.5;
}

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	welt.y = textureLod(hoehe, karte(welt.xz), 0.0).r;
	VERTEX.y = welt.y;
}

vec3 dreifach(sampler2D bild, vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(bild, p.zy).rgb * w.x + texture(bild, p.xz).rgb * w.y + texture(bild, p.xy).rgb * w.z;
}

// Abstand zur naechsten Fuge zwischen Schollen (x) und deren Kennzahl (y)
vec2 fugen(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = 9.0;
	float b = 9.0;
	float wer = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(h12(i + g), h12(i + g + 91.7));
			float d = length(g + o - f);
			if (d < a) {
				b = a;
				a = d;
				wer = h12(i + g + 13.1);
			} else if (d < b) {
				b = d;
			}
		}
	}
	return vec2(b - a, wer);
}

void fragment() {
	vec2 uv = karte(welt.xz);
	float e = 1.4;
	float hx = texture(hoehe, uv + vec2(e / breit, 0)).r - texture(hoehe, uv - vec2(e / breit, 0)).r;
	float hz = texture(hoehe, uv + vec2(0, e / breit)).r - texture(hoehe, uv - vec2(0, e / breit)).r;
	vec3 n = normalize(vec3(-hx, 2.0 * e, -hz));
	float weit = length(CAMERA_POSITION_WORLD - welt);
	float nah = smoothstep(420.0, 40.0, weit);
	float fein = fbm3(welt * 0.35, 5) - 0.47;
	float grob = fbm2(welt.xz * 0.021, 4) - 0.47;
	vec3 m = texture(maske, uv).rgb;
	vec3 stein = dreifach(fels, welt * 0.07, n) * 0.6 + dreifach(fels, welt * 0.013, n) * 0.5;
	float grau = dot(stein, vec3(0.33));
	stein = mix(vec3(grau), stein, 0.35) * vec3(0.30, 0.27, 0.27) * (0.75 + fein * 1.3);
	// Asche liegt auf flachen Stellen
	float flach = smoothstep(0.90, 0.985, n.y + fein * 0.05);
	vec3 asche = texture(sand, welt.xz * 0.09).rgb;
	asche = vec3(dot(asche, vec3(0.33))) * vec3(0.27, 0.235, 0.225) * (0.8 + grob);
	vec3 col = mix(stein, asche, flach * smoothstep(-0.12, 0.16, fein + grob) * 0.8);
	// Schollen mit Fugen, zur Lava hin gluehen sie
	vec2 wirr = welt.xz + 1.6 * vec2(rau2(welt.xz * 0.5), rau2(welt.zx * 0.5 + 7.0));
	vec2 f = fugen(wirr * 0.17);
	vec2 f2 = fugen(wirr * 0.55 + 31.0);
	float fuge = smoothstep(0.07, 0.0, f.x) * (1.0 - m.r);
	float fuge2 = smoothstep(0.08, 0.0, f2.x) * (1.0 - m.r) * nah;
	col *= (0.78 + 0.45 * f.y) * (1.0 - 0.65 * max(fuge, fuge2 * 0.7) * nah);
	// Strasse und Platz: verlegte Platten, ausgetreten
	vec2 q = welt.xz / vec2(1.5, 1.1);
	q.x += floor(q.y) * 0.5;
	vec2 k = abs(fract(q) - 0.5);
	float platte = h12(floor(q));
	float naht = smoothstep(0.455, 0.49, max(k.x, k.y) + (fein) * 0.03);
	vec3 weg = dreifach(fels, welt * 0.16, n);
	weg = mix(vec3(dot(weg, vec3(0.33))), weg, 0.3) * vec3(0.30, 0.265, 0.26) * (0.62 + 0.55 * platte + fein * 0.7);
	weg = mix(weg, vec3(0.020, 0.017, 0.017), naht * 0.85 * smoothstep(160.0, 30.0, weit));
	float strasse = smoothstep(0.35, 0.65, m.r + fein * 0.6);
	col = mix(col, weg, strasse);
	float b = 0.30;
	vec3 stoss = vec3(fbm3((welt + vec3(b, 0, 0)) * 0.6, 5), 0.0, fbm3((welt + vec3(0, 0, b)) * 0.6, 5)) - fbm3(welt * 0.6, 5) * vec3(1, 0, 1);
	n = normalize(n - stoss * mix(2.4, 0.5, strasse) * smoothstep(900.0, 60.0, weit));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = mix(0.90, 0.78, strasse);
	SPECULAR = 0.18;
	float puls = 0.75 + 0.25 * sin(film_zeit * 1.3 + f.y * 20.0);
	vec3 glut = vec3(1.0, 0.20, 0.025);
	vec3 licht = glut * (smoothstep(0.035, 0.0, f.x) * smoothstep(0.45, 0.85, m.b + fein * 0.4) * 2.6 * puls + smoothstep(0.04, 0.0, f2.x) * smoothstep(0.65, 1.0, m.b + fein * 0.4) * 1.6) * (1.0 - m.r) * smoothstep(0.55, 0.88, n.y);
	// Widerschein der Lava auf den Ufern
	licht += col * vec3(6.0, 1.35, 0.22) * m.b * m.b * (0.5 + 0.8 * clamp(1.0 - n.y, 0.0, 1.0)) * (0.9 + 0.1 * sin(film_zeit * 2.1 + welt.x * 0.2));
	// Lava am Berg: heisser Kern, dunkle Raender, sie laeuft
	float fl = fbm2(vec2(welt.x + welt.z, welt.y * 0.7 + film_zeit * 9.0) * 0.045, 5);
	float ader = smoothstep(0.15, 0.95, m.g + (fl - 0.47) * 0.8);
	float fl2 = fbm2(vec2(welt.x + welt.z, welt.y * 0.45 + film_zeit * 7.0) * 0.16 + fl * 3.0, 5);
	float hitze = clamp(m.g * 0.55 + (fl2 - 0.47) * 2.6 + (fl - 0.47) * 1.4, 0.0, 1.0);
	vec3 strom = mix(vec3(0.16, 0.014, 0.004), vec3(1.25, 0.20, 0.018), smoothstep(0.10, 0.45, hitze));
	strom = mix(strom, vec3(1.7, 0.60, 0.10), smoothstep(0.75, 1.10, hitze));
	licht += strom * ader + glut * m.g * 0.40;
	EMISSION = licht;
}
