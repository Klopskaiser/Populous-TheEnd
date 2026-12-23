shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// Phase 10j: the water that reaches the disc's rim pours off into space. A static
// curtain around the submerged part of the rim (see TerrainRim), with the pattern
// scrolled downward — one draw call, no tick, no particles. The project has
// no GPUParticles3D anywhere; the house style is MultiMesh plus animated meshes.
//
// 2026-11-15 (user: "der Wasserfall ist nicht wirklich sichtbar"). Two causes:
//   * The fade read UV.y as if it ran 0..1 over the fall — it runs 0..height in
//     TILES (4,25 for a 34-m fall), so the curtain was fully transparent 8 m
//     below the lip. The fall fraction now comes from `height_tiles`.
//   * It was a LIT surface hanging in the void, where only the dim ambient light
//     reaches a vertical face: near black against the black sky. It is now
//     UNSHADED — the water carries its own light, as if lit from the depth it
//     falls into (`glow`) — so it reads from every side.
// It also leaves the lip in a short ARC (`arc_out`) before it drops straight
// down: a curtain hanging exactly under the edge is hidden by that very edge
// from the game camera, which looks down from inside the disc.
//
// The colours are the SAME uniforms as the sea (water.gdshader) so the lip cannot
// drift out of tune with the surface it flows out of.

uniform vec3 deep : source_color = vec3(0.0, 0.01, 0.34);
uniform vec3 crest : source_color = vec3(0.01, 0.05, 0.48);
// Metres of UV travel per second.
uniform float scroll_speed = 1.6;
// Vertical tiling length in metres — how tall one repeat of the streak pattern is.
uniform float tile = 8.0;
// Height of the whole fall in tiles (mesh UV.y at the bottom edge).
uniform float height_tiles = 4.25;
// Over how much of the fall the alpha fades out toward the bottom (0..1 of height).
uniform float fade_fraction = 0.45;
// How far the water shoots out past the lip (metres) and over which drop (metres)
// it reaches that distance before falling straight.
uniform float arc_out = 1.4;
uniform float arc_drop = 3.0;
// Light the water carries: tint and strength of the glow that grows with depth.
uniform vec3 glow : source_color = vec3(0.55, 0.80, 1.0);
uniform float glow_strength = 0.55;
// Brightness of the foam streaks.
uniform float foam = 0.9;
// 2026-12-05 (user: "am Rand ist so ein weisser Schein, wo es zum Wasserfall
// uebergeht, was unrealistisch wirkt"). The lip used to be mixed 60 % toward white
// over the top 5 % of the fall: a flat, structureless pale band right under the sea's
// edge. Real water stays smooth and dark as it tips over and only breaks up white
// once it has picked up speed. So the lip is now the SEA's colour (`lip_gain`: this
// curtain is unshaded, the sea next to it is lit, so the plain deep/crest pair would
// read darker than the surface it pours out of), and streaks and foam fade in over
// `break_up` of the fall.
uniform float lip_gain = 1.3;
uniform float break_up = 0.22;

// Cloudy weather (WeatherView): the curtain is unshaded, the sea beside it is not.
global uniform vec3 weather_tint;

varying vec2 band_uv;

// Cheap 1D hash: the streak pattern across the fall.
float hash11(float x) {
	return fract(sin(x * 78.233) * 43758.5453);
}

// Smooth 1D noise across the fall, so neighbouring streaks blend instead of
// standing side by side as hard columns.
float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash11(i), hash11(i + 1.0), f);
}

void vertex() {
	band_uv = UV;
	// The mesh hangs vertically; the launch arc is added here (NORMAL = outward).
	float drop = UV.y * tile;
	VERTEX += NORMAL * arc_out * (1.0 - exp(-drop / max(arc_drop, 0.01)));
}

void fragment() {
	// 0 at the lip, 1 at the bottom of the fall.
	float fall = clamp(band_uv.y / max(height_tiles, 0.001), 0.0, 1.0);
	// Three scales of streaks, each falling at its own speed (the fine ones race).
	float u = band_uv.x;
	float wide = noise1(u * 5.0);
	float mid = noise1(u * 21.0 + 3.7);
	float fine = noise1(u * 83.0 + 9.1);
	// UV.y GROWS downward, so a pattern that falls needs `y - t`: with `y + t` the
	// streaks climbed the curtain (user report 2026-11-15: "laeuft rueckwaerts").
	float t = TIME * scroll_speed / tile;
	float v1 = fract(band_uv.y * 0.6 - t * 0.8 + wide * 1.1);
	float v2 = fract(band_uv.y * 1.7 - t * 1.3 + mid * 1.6);
	float v3 = fract(band_uv.y * 4.5 - t * 2.1 + fine * 2.2);
	float streak = 0.50 * (0.5 + 0.5 * sin(v1 * 6.2831853))
		+ 0.32 * (0.5 + 0.5 * sin(v2 * 6.2831853))
		+ 0.18 * (0.5 + 0.5 * sin(v3 * 6.2831853));
	// Where a wide and a medium streak coincide the water is whipped white.
	float white = smoothstep(0.55, 0.9, streak * (0.6 + 0.8 * wide * mid));

	// 0 at the lip (smooth water, the sea's colour), 1 once it has broken up.
	float broken = smoothstep(0.0, break_up, fall);
	// The sea's colour at the lip, its crest/deep ripple only faintly in the streaks.
	vec3 lip_col = mix(deep, crest, 0.5 + 0.2 * (streak - 0.5)) * lip_gain;
	vec3 col = mix(lip_col, mix(deep * 1.6, crest * 1.5, streak), broken);
	col = mix(col, vec3(1.0), clamp(white * foam * broken, 0.0, 1.0));
	col += glow * glow_strength * smoothstep(0.0, 0.9, fall) * (0.4 + 0.6 * streak);

	ALBEDO = col * weather_tint;
	// Opaque at the lip like the sea it continues, thinning out between the streaks
	// further down and dissolving into space.
	float body = mix(mix(1.0, 0.92, broken), 0.45 + 0.5 * streak,
		smoothstep(0.1, 0.7, fall));
	ALPHA = body * (1.0 - smoothstep(1.0 - fade_fraction, 1.0, fall));
}
