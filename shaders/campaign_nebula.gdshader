shader_type canvas_item;

// Campaign screen (2026-12-22): paints the nebula panorama ONCE into a viewport texture
// (SolarSystemView). Equirectangular; the clouds are 3D noise on the direction, so there
// is no seam. campaign_sky.gdshader adds the stars on top.

uniform vec3 deep : source_color = vec3(0.012, 0.014, 0.040);
uniform vec3 violet : source_color = vec3(0.30, 0.13, 0.52);
uniform vec3 blue : source_color = vec3(0.08, 0.24, 0.55);
uniform vec3 teal : source_color = vec3(0.06, 0.42, 0.42);
uniform vec3 ember : source_color = vec3(0.75, 0.30, 0.16);

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int o = 0; o < 6; o++) {
		sum += noise(p) * amp;
		p = p * 2.03 + vec3(17.1, 9.2, 5.7);
		amp *= 0.5;
	}
	return sum;
}

void fragment() {
	float lon = UV.x * TAU;
	float lat = UV.y * PI;
	vec3 d = vec3(cos(lon) * sin(lat), cos(lat), sin(lon) * sin(lat));

	// Warped clouds: noise displaced by noise gives wisps instead of blobs.
	vec3 warp = vec3(fbm(d * 2.1 + 3.0), fbm(d * 2.1 + 11.0), fbm(d * 2.1 + 23.0)) - 0.5;
	float cloud = fbm(d * 2.4 + warp * 2.6);
	float fine = fbm(d * 6.5 + warp * 3.2 + 40.0);
	float hue = fbm(d * 1.5 + 71.0);

	// The star river: a tilted band where the clouds are dense and warm.
	float band = exp(-pow(dot(d, normalize(vec3(0.25, 0.86, -0.38))) - 0.12 + warp.x * 0.35, 2.0) * 14.0);
	float mass = smoothstep(0.42, 0.85, cloud + band * 0.24);
	float dust = smoothstep(0.52, 0.70, fine) * band;

	vec3 tint = mix(blue, violet, smoothstep(0.38, 0.62, hue));
	tint = mix(tint, teal, smoothstep(0.60, 0.74, fbm(d * 1.9 + 130.0)));
	vec3 col = deep * (0.6 + 0.8 * cloud);
	col += tint * mass * (0.30 + 0.85 * fine);
	col += ember * band * pow(mass, 2.0) * smoothstep(0.45, 0.75, fine) * 0.55;
	col += vec3(0.30, 0.32, 0.42) * band * fine * 0.16;
	col *= 1.0 - dust * 0.62;
	COLOR = vec4(col, 1.0);
}
