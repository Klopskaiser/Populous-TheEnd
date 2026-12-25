shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Trailer Nr. 7: heller Korallensand, am Saum nass (strand_nass), unter Wasser mit Kaustik, mit der Schleifspur der Lamia;
// landeinwaerts Strandgras, gruene Huegel und Felskegel.

#include "gemeinsam.gdshaderinc"
#include "strand_welle.gdshaderinc"
#include "strand_gelaende.gdshaderinc"

uniform sampler2D korn : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D kaustik : filter_linear_mipmap, repeat_enable;
uniform sampler2D schaum : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D spur : filter_linear, repeat_disable;
uniform sampler2D gras : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fels : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 spur_feld = vec4(-6.0, -6.0, 8.0, 12.0);
uniform float spur_breit = 0.10;
uniform float dunkel = 0.0;
varying vec3 welt;

void vertex() {
	VERTEX.xz = netz_ort(VERTEX.xz);
	welt = VERTEX;
	welt.y = sandhoehe(welt.xz);
	VERTEX.y = welt.y;
}

vec3 dreifach(sampler2D bild, vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(bild, p.zy).rgb * w.x + texture(bild, p.xz).rgb * w.y + texture(bild, p.xy).rgb * w.z;
}

// Querschnitt der Rille (m): Mulde mit aufgeworfenen Waellen
float rille(vec2 s, float t) {
	float da = smoothstep(0.0, 0.18, t - s.y);
	float q = s.x / spur_breit;
	float r = (abs(q) - 1.45) / 0.42;
	return da * (0.011 * exp(-r * r) - 0.026 * exp(-q * q * q * q));
}

vec2 spurlage(vec2 p) {
	vec2 uv = (p - spur_feld.xy) / spur_feld.zw;
	return clamp(uv, 0.0, 1.0) == uv ? textureLod(spur, uv, 0.0).rg : vec2(9.0, 99.0);
}

void fragment() {
	float t = film_zeit - 20.0;
	vec2 p = welt.xz;
	float weit = length(CAMERA_POSITION_WORLD - welt);
	float e = clamp(0.08 + weit * 0.004, 0.08, 1.6);
	vec2 gefaelle = vec2(sandhoehe(p + vec2(e, 0.0)) - sandhoehe(p - vec2(e, 0.0)), sandhoehe(p + vec2(0.0, e)) - sandhoehe(p - vec2(0.0, e))) / (2.0 * e);
	vec3 n = normalize(vec3(-gefaelle.x, 1.0, -gefaelle.y));
	float y = welt.y;

	// Schleifspur
	vec2 s = spurlage(p);
	float spurhoehe = 0.0;
	float verwischt = 1.0;
	if (abs(s.x) < 0.6 && t > s.y) {
		verwischt = exp(-max(t - s.y - 1.4, 0.0) * (0.10 + 0.55 * smoothstep(0.050, 0.0, y)));
		spurhoehe = rille(s, t) * verwischt;
		float g = 0.012;
		n = normalize(n - verwischt * vec3(rille(spurlage(p + vec2(g, 0.0)), t) * verwischt - spurhoehe, 0.0, rille(spurlage(p + vec2(0.0, g)), t) * verwischt - spurhoehe) / g);
	}

	vec2 feucht = strand_nass(p.x, p.y, t, y + spurhoehe * 0.6 + 0.0015 * (texture(korn, p * 0.21).b - 0.5));
	if (weit > 90.0) {
		feucht = vec2(smoothstep(0.10, 0.0, y), 0.0);
	}
	float nass = feucht.x;

	// Sand: Koerner, Flecken, auf trockenem Sand Windrippeln, auf nassem das Muster des Ruecklaufs
	vec3 k1 = texture(korn, p * 2.7).rgb;
	vec3 k2 = texture(korn, p * mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * 0.43).rgb;
	float k3 = texture(korn, p * 0.047).b;
	vec3 sand = mix(vec3(0.500, 0.385, 0.235), vec3(0.610, 0.490, 0.320), clamp(0.5 * k2.b + 0.7 * k3 - 0.1, 0.0, 1.0));
	sand *= 0.80 + 0.40 * mix(k1.r, 0.5, smoothstep(1.5, 9.0, weit));
	float krume = step(0.93, h12(floor(p * 210.0))) * smoothstep(3.0, 0.8, weit);
	sand = mix(sand, mix(vec3(0.20, 0.13, 0.09), vec3(0.86, 0.80, 0.72), h12(floor(p * 210.0) + 7.0)), krume * 0.55);
	float g = 0.0035;
	vec2 fein = vec2(texture(korn, (p + vec2(g, 0.0)) * 2.7).r, texture(korn, (p + vec2(0.0, g)) * 2.7).r) - k1.r;
	mat2 quer = mat2(vec2(0.0, 1.0), vec2(1.0, 0.0));
	float g2 = 0.012;
	vec2 roll = vec2(texture(korn, quer * (p + vec2(g2, 0.0)) * 0.62).g, texture(korn, quer * (p + vec2(0.0, g2)) * 0.62).g) - texture(korn, quer * p * 0.62).g;
	float detail = smoothstep(14.0, 1.0, weit);
	n = normalize(n - vec3(fein.x, 0.0, fein.y) * 0.42 * detail * (1.0 - 0.72 * nass) - vec3(roll.x, 0.0, roll.y) * 0.50 * smoothstep(30.0, 4.0, weit) * mix(0.75, 1.0, nass) * smoothstep(-0.9, -0.02, y));
	vec3 col = mix(sand, sand * vec3(0.37, 0.315, 0.255), nass);
	col = mix(col, vec3(0.80, 0.82, 0.80), feucht.y * smoothstep(0.50, 0.75, texture(schaum, p * 1.7).r + 0.25 * texture(schaum, p * 0.9).g) * 0.75 * smoothstep(40.0, 10.0, weit));
	float rau = mix(0.95, 0.50, nass);

	// Bewuchs
	float grob = fbm2(p * 0.09, 4) - 0.47;
	float breit_ = fbm2(p * 0.016 + 5.0, 4) - 0.47;
	float gruen = smoothstep(1.20, 1.95, y + grob * 2.6 + 0.4 * breit_) * smoothstep(9.0, 17.0, p.x + max(-p.y - 40.0, 0.0) * 3.0);
	if (gruen > 0.001) {
		vec3 halm = texture(gras, p * 0.23).rgb * mix(vec3(1.35, 1.30, 0.62), vec3(0.95, 1.22, 0.62), smoothstep(-0.12, 0.2, breit_));
		vec3 wald = mix(vec3(0.045, 0.120, 0.030), vec3(0.150, 0.240, 0.045), smoothstep(0.32, 0.68, fbm2(p * 0.055, 5)));
		halm = mix(halm, wald, smoothstep(3.0, 9.0, y + grob * 5.0));
		// Kronen der fernen Waelder als Beulen
		float b = 2.2;
		float beule = fbm2(p * 0.16, 4);
		vec2 stoss = vec2(fbm2((p + vec2(b, 0.0)) * 0.16, 4), fbm2((p + vec2(0.0, b)) * 0.16, 4)) - beule;
		float hain = smoothstep(4.0, 10.0, y);
		vec3 stein = dreifach(fels, welt * vec3(0.045, 0.020, 0.045), n);
		stein = mix(vec3(dot(stein, vec3(0.33))), stein, 0.4) * vec3(0.98, 0.84, 0.68) * (0.50 + 0.9 * fbm2(vec2(p.x + p.y, y * 0.25) * 0.09, 4));
		float steil = smoothstep(0.34, 0.50, 1.0 - n.y + (beule - 0.47) * 0.35);
		n = normalize(n - vec3(stoss.x, 0.0, stoss.y) * 2.6 * hain * gruen);
		halm = mix(halm * mix(1.0, 0.55 + 0.95 * beule, hain), stein, steil);
		col = mix(col, halm, gruen);
		rau = mix(rau, 0.92, gruen);
	}

	// Kaustik unter Wasser; die Sonne scheint schraeg hinein
	float stand = weit < 140.0 ? wasserstand(p.x, p.y, t) : 0.0;
	float tief = stand - y;
	vec3 licht = vec3(0.0);
	if (tief > 0.0) {
		vec2 q = p + vec2(0.8, -0.25) * tief;
		float a = texture(kaustik, q * 0.31 + vec2(0.021, 0.013) * t).r;
		float b = texture(kaustik, q.yx * 0.27 - vec2(0.017, 0.024) * t).r;
		float netz = pow(min(a, b), 1.6) * smoothstep(0.02, 0.22, tief) * exp(-tief * 0.22);
		licht = col * vec3(1.9, 2.5, 2.4) * netz * smoothstep(120.0, 25.0, weit) * (1.0 - 0.9 * dunkel);
		col *= mix(1.0, 1.45, smoothstep(0.0, 0.5, tief));      // unter Wasser wirkt der Sand wieder heller
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rau;
	SPECULAR = mix(0.12, 0.35, nass);
	EMISSION = licht;
	AO = 1.0;
}
