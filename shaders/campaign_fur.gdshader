shader_type spatial;
render_mode diffuse_burley, specular_disabled;

// Campaign screen (2026-12-22): fur made of shells. ShamanStage chains this shader through
// next_pass, shell 0 is the skin, each further one lies a little higher and keeps only the
// strands that are that long. The model (tools/einheiten/menue.py) brings the rest pose in
// UV/UV2, so the strands stick to the body while it moves, and the length in UV2.y.

uniform float shell = 0.0;          // 0 = skin .. 1 = tips
uniform float fur_length = 0.066;   // metres at length 1
uniform vec3 rim_tint : source_color = vec3(0.45, 0.62, 1.0);
uniform float rim = 0.28;

varying vec3 rest;
varying float hair;

float hash1(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	// glTF flips v, the exporter wrote 1 - v.
	rest = vec3(UV.x, 1.0 - UV.y, UV2.x);
	hair = clamp(1.0 - UV2.y, 0.0, 1.0);
	float up = shell * hair * fur_length;
	// The tips hang down and lie back.
	vec3 comb = vec3(0.0, -0.85, -0.25);
	comb -= NORMAL * dot(comb, NORMAL);
	VERTEX += NORMAL * up * 0.72 + comb * up * shell * 0.95;
}

void fragment() {
	// Cells stretched along the body: each holds one strand.
	vec3 p = rest * vec3(330.0, 330.0, 120.0);
	vec3 cell = floor(p);
	float grow = hash1(cell);
	float tone = hash1(cell + 19.0);
	float clump = hash1(floor(rest * vec3(70.0, 70.0, 26.0)) + 7.0);
	if (shell > 0.001) {
		float len = mix(0.35, 1.0, grow) * mix(0.75, 1.0, clump);
		vec3 off = fract(p) - 0.5;
		float thick = (1.0 - shell / len) * 0.75;
		if (shell > len || length(off.xy) > thick) {
			discard;
		}
	}
	vec3 col = COLOR.rgb;
	float shade = mix(0.50, 1.12, smoothstep(0.0, 0.85, shell));
	// Short fur has no deep roots to be dark in.
	shade = mix(0.94, shade, smoothstep(0.08, 0.40, hair));
	ALBEDO = col * shade * (0.86 + 0.24 * tone) * (0.93 + 0.14 * clump);
	ROUGHNESS = 0.9;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_tint * edge * rim * (0.25 + 0.75 * shell) * (0.3 + col);
}
