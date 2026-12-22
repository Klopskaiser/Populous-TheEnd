shader_type spatial;
render_mode diffuse_burley, specular_disabled;

// Campaign screen (2026-12-22): ground and rocky underside of a world disc. The colour
// comes with the mesh (DiscPlanet), this adds grain, layers in the rock and a cool rim.

uniform vec3 rim_tint : source_color = vec3(0.35, 0.55, 0.95);
uniform float rim = 0.35;

varying vec3 obj;

float hash1(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash1(i), hash1(i + vec3(1, 0, 0)), f.x), mix(hash1(i + vec3(0, 1, 0)), hash1(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash1(i + vec3(0, 0, 1)), hash1(i + vec3(1, 0, 1)), f.x), mix(hash1(i + vec3(0, 1, 1)), hash1(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	obj = VERTEX;
}

void fragment() {
	float grain = noise(obj * 7.0) * 0.5 + noise(obj * 19.0) * 0.3 + noise(obj * 41.0) * 0.2;
	float layers = noise(vec3(obj.x * 0.7, obj.y * 9.0, obj.z * 0.7));
	float under = smoothstep(0.0, -0.4, obj.y);
	vec3 col = COLOR.rgb * mix(0.72 + 0.56 * grain, 0.50 + 0.55 * layers + 0.30 * grain, under);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	float edge = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	EMISSION = rim_tint * edge * rim * mix(0.35, 1.0, under);
}
