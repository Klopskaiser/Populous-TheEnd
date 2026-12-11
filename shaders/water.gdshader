shader_type spatial;
render_mode cull_disabled;

// Opaque Populous-style sea (see Terrain._ensure_water). Nothing below the
// surface is ever meant to be visible; that is what makes a drowned unit vanish
// for free.
//
// The surface rolls with a small three-wave sum: the vertices are displaced
// vertically (needs the plane subdivision set in Terrain._ensure_water), the
// normal is rebuilt from the same function so the light actually travels over
// the swell, and the crest tint reuses the height that was already computed.
// The amplitude is deliberately tiny (a few centimetres) so the visible
// waterline still matches the gameplay threshold SEA_LEVEL + Unit.WATER_EPS.

uniform vec3 deep : source_color = vec3(0.0, 0.01, 0.34);
uniform vec3 crest : source_color = vec3(0.01, 0.05, 0.48);
// Wave height in metres (peak of the summed waves).
uniform float wave_height = 0.07;
// Radians per metre — 0.35 gives a ~18 m swell, far longer than one subdivision
// cell, so the surface never looks faceted.
uniform float wave_scale = 0.35;
uniform float wave_speed = 0.9;
// Phase 10j: the sea is cut to the DISC. The plane stays a square PlaneMesh so its
// subdivision (and with it the wave displacement) is untouched — the fragments
// outside the disc are simply discarded. That is also why there is only ONE material
// path now: a StandardMaterial3D cannot discard, so the optional water texture is
// fed in here instead of replacing the whole material.
//
// The cut is RADIAL, at TerrainData.rim_radius(). That only works because the land's
// mesh vertices are snapped onto the very same circle (vertex_mesh_xz), so sea edge and
// land edge coincide. While the land still ended on a cell staircase this had to be a
// cell mask instead: a circular cut then overhung the rock by up to half a metre, which
// showed as a strip of water below the land at the rim ("sieht am Rand wie eine Torte
// aus") and hid the waterfall behind the overhang.
uniform vec2 disc_center = vec2(64.0, 64.0);
uniform float disc_radius = 64.0;
//
// 2026-12-05 (user: "die Wassertextur erzeugt unschoene Rechtecke und passt nicht zur
// Wasserfallfarbe"). The optional texture is now a GREY DETAIL MAP (mean 0.5, see
// tests/tool_terrain_textures.gd), not a colour:
//   * The colour stays `deep`/`crest` — the very uniforms the waterfall gets — and the
//     map only moves the brightness by +-detail_strength. A coloured texture multiplied
//     in had turned the sea near-black ultramarine next to the light-blue fall.
//   * The tile is a fixed size in METRES (detail_tile_m). The old UV
//     (world_xz * size * 0.05 * 0.02) shrank the tile on larger maps — 6.9 m on the
//     standard map, 2.3 m on the huge one — and drew a dense grid.
//   * Two layers, the second rotated, scaled by an irrational-ish ratio and drifting
//     the other way: their sum never repeats on a visible lattice.
//   * No source_color on the sampler: the map is data, read linear.
uniform sampler2D albedo_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_tex = false;
uniform float detail_tile_m = 22.0;
uniform float detail_strength = 0.16;
// Metres per second each layer drifts.
uniform float detail_drift = 0.35;
// Optional COLOUR map (WorldLook, 2026-12-10 — the volcano world's blood-red sea):
// with it the sea's colour comes from the map itself, laid out and drifting exactly
// like the detail map, and only the wave crests brighten it. `deep`/`crest` should
// then be set to the map's dark and light tone: the waterfall still uses them.
uniform sampler2D tint_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_tint_tex = false;
// Finite-difference step for the normal, in metres.
const float NORMAL_EPS = 0.75;

varying float wave;
varying vec2 world_xz;

// Normalised swell in roughly [-1, 1].
float wave_at(vec2 p, float t) {
	return 0.4 * sin(p.x * wave_scale + t * wave_speed)
		+ 0.4 * sin(p.y * wave_scale * 0.8 - t * wave_speed * 0.7)
		+ 0.2 * sin((p.x + p.y) * wave_scale * 1.7 + t * wave_speed * 1.3);
}

void vertex() {
	vec2 wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	world_xz = wxz;
	wave = wave_at(wxz, TIME);
	VERTEX.y += wave * wave_height;
	// Rebuild the normal from the same function (central differences). The plane
	// is axis-aligned and unrotated, so model space and world space agree here.
	float hx = wave_at(wxz + vec2(NORMAL_EPS, 0.0), TIME)
		- wave_at(wxz - vec2(NORMAL_EPS, 0.0), TIME);
	float hz = wave_at(wxz + vec2(0.0, NORMAL_EPS), TIME)
		- wave_at(wxz - vec2(0.0, NORMAL_EPS), TIME);
	NORMAL = normalize(vec3(
		-hx * wave_height, 2.0 * NORMAL_EPS, -hz * wave_height));
}

void fragment() {
	// Outside the disc there is no world, so there is no sea either.
	if (length(world_xz - disc_center) > disc_radius) {
		discard;
	}
	// No trig in the fragment stage at all — the crest tint rides the varying.
	vec3 col = mix(deep, crest, clamp(wave * 0.5 + 0.5, 0.0, 1.0));
	if (use_tint_tex) {
		vec2 drift = vec2(TIME * detail_drift);
		vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * world_xz;
		vec3 a = texture(tint_tex, (world_xz + drift) / detail_tile_m).rgb;
		vec3 b = texture(tint_tex, (q - drift * vec2(0.7, -1.1)) / (detail_tile_m * 0.618)).rgb;
		// The lighter of the two layers wins a little, so the streaks of both stay
		// visible instead of averaging out.
		col = mix(0.5 * (a + b), max(a, b), 0.5) * mix(0.8, 1.25, clamp(wave * 0.5 + 0.5, 0.0, 1.0));
	} else if (use_tex) {
		vec2 drift = vec2(TIME * detail_drift);
		float a = texture(albedo_tex, (world_xz + drift) / detail_tile_m).r;
		// Rotated ~37 degrees, 0.618 of the size, drifting against the first layer.
		vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * world_xz;
		float b = texture(albedo_tex,
			(q - drift * vec2(0.7, -1.1)) / (detail_tile_m * 0.618)).r;
		// a + b - 1: signed detail around 0 (each map has std 0.17, the sum ~0.24),
		// so the brightness moves by about +-detail_strength in most places.
		col *= 1.0 + detail_strength * (a + b - 1.0) * 2.0;
	}
	ALBEDO = col;
	ROUGHNESS = 0.25;
	METALLIC = 0.1;
}
