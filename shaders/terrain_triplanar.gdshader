shader_type spatial;

// Textured terrain material (used when assets/textures/terrain/{sand,grass,
// rock}.png exist — see Terrain._create_material). World-space projection:
// sand/grass are sampled top-down only (they only show on near-flat ground on
// a heightmap), rock is fully triplanar so cliffs do not smear. No UVs are
// needed, which keeps the runtime deformation path (rebuild_chunks) untouched.
//
// ANTI-TILING. At uv_scale 0.25 one tile is 4 m, and the camera sees 60-100 m
// of ground at once: 15-25 copies of the same image in one screenful. Two
// separate symptoms come out of that and they need two separate cures:
//   (a) the REPETITION itself is legible as a grid, even with a perfectly
//       seamless image — the eye locks onto any recognisable blob recurring on
//       a lattice. Cure: break the lattice (anti_tile_mode 1 and 2).
//   (b) a NON-SEAMLESS source adds a hard discontinuity on every tile border,
//       which draws that lattice for you. Cure: never show a tile border at
//       full weight (seam_blend; mode 2 helps, but only partially).
// All of it is shader-only on the same three images: no splatmap, no noise
// texture on disk, no PBR maps. The real fix for (b) is still a seamless
// source image — this only hides it.

// filter_linear_mipmap_anisotropic (was: filter_linear_mipmap). At this
// camera's grazing angles isotropic mip selection picks a far too high level
// along the view direction and the distance turns to mush. That HIDES the
// tiling by destroying the texture — anisotropy keeps the detail and lets the
// code below do the actual work. Capped by ProjectSettings
// rendering/textures/default_filters/anisotropic_filtering_level.
uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

// --- scorched ground (2026-12-10) -------------------------------------------
// Burnt earth where lava ran. The burn level is NOT a vertex attribute but a
// map: one texel per terrain cell (TerrainData.scorch, R8, 0 = normal, 1 =
// freshly burnt), sampled by world position. The level changes every second
// while the ground recovers, and as a texture that is one small upload instead
// of a rebuild of every burnt chunk mesh.
uniform sampler2D scorch_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scorch_map : hint_default_black, filter_linear, repeat_disable;
// Edge length of the map in metres; 0 switches the whole layer off (no burnt
// ground yet, or scorched.png missing).
uniform float scorch_map_size = 0.0;
// World frequency of the noise that frays the burn edge and makes the ground
// come back in patches instead of as one uniform fade.
uniform float scorch_patch_scale : hint_range(0.2, 4.0) = 1.3;

// Height thresholds, set from Terrain.SAND_TOP / ROCK_BOTTOM. The defaults now
// MATCH those (TerrainData.GRASS_MIN / GRASS_MAX = 3.5 / 10.0) — the old
// 6.5 / 13.0 made every inspector preview of this material a lie.
// Snow on the peaks (2026-12-21, per world: WorldLook.snow_height; off when above
// SNOW_OFF). It lies from snow_height on, the line wavers by a slow noise, and it
// thins out on steep faces (only crests and ledges stay white).
uniform sampler2D snow_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float snow_height = 100000.0;
uniform float snow_fade = 3.0;
uniform float snow_slope_min = 0.42;
uniform float snow_slope_max = 0.72;

// Dusty worlds (2026-12-22, WorldLook.ground_tint): the open ground keeps its texture's
// light and dark but takes this colour; rock keeps most of its own. 0 = off.
uniform vec3 ground_tint : source_color = vec3(1.0);
uniform float ground_tint_strength : hint_range(0.0, 1.0) = 0.0;
const float SNOW_OFF = 9000.0;
uniform float sand_top = 3.5;
uniform float rock_bottom = 10.0;
uniform float uv_scale = 0.25;
// Steepness range over which any surface fades to rock (on NORMAL.y).
uniform float slope_rock_start = 0.55;
uniform float slope_rock_end = 0.75;
// How strongly the per-vertex height tint (incl. hand-tuned colouring)
// modulates the textures. 0 = pure texture, 1 = full vertex colour.
uniform float vertex_color_mix = 0.35;

// --- dunes (2026-12-11) ------------------------------------------------------
// Sand dunes on the beach, as SHADING ONLY (user: "nur optisch, keine
// Terrainaenderung"): a procedural height field bends the normal and tints the
// sand, the mesh stays as it is. Units, buildings and the waterline are not
// touched, and a deformed beach carries its dunes along because the field hangs
// on the world position and the sand band alone.
// 0 switches the dunes off.
uniform float dune_strength : hint_range(0.0, 2.0) = 1.0;
// Crest to crest, in metres.
uniform float dune_wavelength : hint_range(2.0, 12.0) = 5.0;
// Height the shading pretends, in metres.
uniform float dune_height : hint_range(0.0, 1.5) = 0.8;
// The wind blows along this direction (world xz); the crests lie across it. It
// follows the sun's bearing in scenes/main.tscn, so the lee sides fall in shade.
uniform vec2 dune_wind = vec2(0.574, -0.819);
uniform float sea_level = 2.0;

// --- anti-tiling -----------------------------------------------------------
// Set from Terrain.TERRAIN_ANTI_TILE_MODE. A UNIFORM branch: every fragment of
// every chunk takes the same path, so there is no wave divergence — only the
// fetch count changes.
uniform int anti_tile_mode : hint_enum("Aus", "Guenstig", "Stark") = 1;

// mode 1: frequency of the macro layer as a fraction of the detail layer.
// 0.1873 is deliberately NOT 1/5 or 1/4: with an integer ratio the two
// lattices line up again every few tiles and you have merely built a bigger
// grid. At 0.1873 the beat period is longer than the disc.
uniform float macro_ratio : hint_range(0.05, 0.5) = 0.1873;
uniform float macro_strength : hint_range(0.0, 1.0) = 0.55;
// Wavelength (metres) of the dominant octave of the procedural value noise.
// ~42 m is about half a screen at the usual camera height: large enough to
// read as "this patch of meadow is lighter", small enough to recur per view.
uniform float macro_noise_wavelength : hint_range(8.0, 120.0) = 42.0;
uniform float macro_noise_strength : hint_range(0.0, 1.0) = 0.35;

// mode 2: 1.0 = the reference scale, ~3.46 hex cells per tile edge (~1.15 m
// cells at uv_scale 0.25). Lower = coarser cells.
uniform float hex_scale : hint_range(0.25, 4.0) = 1.0;
// Variance restoration of the 3-tap blend, see sample_stochastic(). 0 = plain
// linear blend (visibly washed out), 1 = full restoration.
uniform float hex_contrast : hint_range(0.0, 1.0) = 1.0;

// Seam cross-fade, INDEPENDENT of anti_tile_mode — it treats symptom (b) and
// combines with either mode. Width of the fade band as a fraction of the half
// tile; 0 disables it and costs nothing, above 0 it doubles the tap count.
uniform float seam_blend : hint_range(0.0, 0.45) = 0.12;

// Any LOD above the real mip count clamps to the last (1x1) level, i.e. the
// average colour of the whole image — a free "mean" without an extra asset.
const float LOD_MEAN = 16.0;
// Layer weights below this contribute less than a quantisation step; skipping
// them saves the whole sample. Algebraically identical to the old nested mix.
const float WEIGHT_EPS = 0.002;

varying vec3 wpos;
varying vec3 wnormal;
varying vec3 vcol;

// --- helpers ---------------------------------------------------------------

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

// Hoskins-style hashes: NO sin(). The classic fract(sin(x) * 43758.5) hash
// gives different results on different drivers because sin() of a huge
// argument is implementation-defined.
float hash12(vec2 p) {
	vec3 p3 = fract(p.xyx * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// Smoothed value noise in [0, 1]. Two of these make the macro mask.
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Dune at a world position: x = height 0..1, y = how much of the slip face (the
// short, steep lee side) the point lies on, 0..1. Along the wind every wavelength
// is one dune: a long windward ramp, then the slip face. Noise bends the crest
// lines and breaks them into separate crescents, so a beach carries a few dunes
// and not a washboard.
vec2 dune_field(vec2 p) {
	vec2 w = normalize(dune_wind);
	vec2 q = vec2(dot(p, w), dot(p, vec2(-w.y, w.x)));
	float bend = (vnoise(q / 9.0) - 0.5) * 6.0 + (vnoise(q / 3.3 + vec2(7.1, 2.3)) - 0.5) * 1.4;
	float f = fract((q.x + bend) / dune_wavelength);
	float ramp = f < 0.74 ? smoothstep(0.0, 0.74, f) : 1.0 - smoothstep(0.74, 1.0, f);
	float lee = smoothstep(0.73, 0.80, f) * (1.0 - smoothstep(0.84, 1.0, f));
	float crescent = smoothstep(0.22, 0.50, vnoise(vec2(q.x / (dune_wavelength * 1.7), q.y / 4.5) + vec2(3.7, 9.2)));
	return vec2(ramp, lee) * crescent;
}

// ONE texture fetch, plus the optional half-tile cross-fade.
//
// Every sample goes through here and every one uses textureGrad with
// explicitly passed gradients. Two reasons, both hard:
//   * mode 2 offsets the UV per hex cell, so implicit derivatives jump at
//     every cell border. The hardware would read that as "minified by a whole
//     texture" and snap to the 1x1 mip: a bright net over the terrain. The
//     gradients of the BASE uv are the correct footprint — a random offset is
//     a translation, and translations do not change derivatives.
//   * the layer/plane weight tests in fragment() are NON-uniform branches
//     around texture reads, where implicit derivatives are undefined by spec.
// Explicit gradients still drive anisotropic filtering on Vulkan.
//
// The cross-fade: tile B is the same image shifted by half a tile, so B's
// borders sit exactly on A's centres and vice versa. The mask is 0 at A's
// centre and reaches 1 exactly ON A's border, so the border is never shown —
// the discontinuity is genuinely gone, not just attenuated (a mask that only
// reached 0.5 would leave half the step).
vec3 tap(sampler2D tex, vec2 uv, vec2 ddx, vec2 ddy) {
	vec3 a = textureGrad(tex, uv, ddx, ddy).rgb;
	if (seam_blend <= 0.0) {
		return a;
	}
	vec2 e = abs(fract(uv) - 0.5) * 2.0;   // 0 at the tile centre, 1 at its border
	float m = smoothstep(1.0 - seam_blend * 2.0, 1.0, max(e.x, e.y));
	vec3 b = textureGrad(tex, uv + vec2(0.5), ddx, ddy).rgb;
	return mix(a, b, m);
}

// --- mode 1: two scales + macro mask ---------------------------------------
//
// The detail layer keeps the close-up look. The macro layer is the SAME image
// at ~1/5 the frequency; only its luminance DEVIATION FROM THE TEXTURE MEAN is
// used, applied as a classic overlay on the detail luminance. Consequences:
//   * neutral where the macro layer sits at its own mean, so nothing is
//     globally darkened or brightened;
//   * it modulates brightness, not hue, so a grass image stays green;
//   * its own repetition period is ~21 m instead of 4 m, and it beats against
//     the detail lattice rather than sitting on it.
// The procedural value noise on top adds a lattice-free component that no
// amount of staring resolves into a grid.
vec3 sample_cheap(sampler2D tex, vec3 mean, vec2 uv, vec2 ddx, vec2 ddy, vec2 world_xz) {
	vec3 base = tap(tex, uv, ddx, ddy);
	vec3 macro = tap(tex, uv * macro_ratio, ddx * macro_ratio, ddy * macro_ratio);

	float bl = max(luma(base), 1e-4);
	// 0.5 = "macro layer is exactly at the image mean" = overlay identity.
	float s = clamp(luma(macro) * 0.5 / max(luma(mean), 1e-4), 0.0, 1.0);
	float ov = bl < 0.5 ? (2.0 * bl * s) : (1.0 - 2.0 * (1.0 - bl) * (1.0 - s));
	float f = mix(1.0, ov / bl, macro_strength);

	// Two octaves, ~42 m and ~16 m. The mean of vnoise is ~0.5, so 0.6 + 0.8 * n
	// averages 1.0: brightness varies by +/-40 % with no net shift.
	float n = 0.62 * vnoise(world_xz / macro_noise_wavelength)
			+ 0.38 * vnoise(world_xz / (macro_noise_wavelength * 0.37) + vec2(31.7, 11.3));
	f *= mix(1.0, 0.6 + 0.8 * n, macro_noise_strength);

	return clamp(base * f, vec3(0.0), vec3(1.0));
}

// --- mode 2: stochastic hex sampling ---------------------------------------
//
// Heitz & Neyret's triangle (hex) grid: skew the plane into a simplex lattice,
// take the enclosing triangle's three vertices and their barycentric weights.
// No texture reads and no derivatives in here, so the branch is harmless.
void tri_grid(vec2 uv, out vec3 w, out vec2 v1, out vec2 v2, out vec2 v3) {
	uv *= 3.4641016;   // 2 * sqrt(3)
	mat2 to_skewed = mat2(vec2(1.0, 0.0), vec2(-0.57735027, 1.15470054));
	vec2 s = to_skewed * uv;
	vec2 base = floor(s);
	vec3 t = vec3(fract(s), 0.0);
	t.z = 1.0 - t.x - t.y;
	if (t.z > 0.0) {
		w = vec3(t.z, t.y, t.x);
		v1 = base;
		v2 = base + vec2(0.0, 1.0);
		v3 = base + vec2(1.0, 0.0);
	} else {
		w = vec3(-t.z, 1.0 - t.y, 1.0 - t.x);
		v1 = base + vec2(1.0, 1.0);
		v2 = base + vec2(1.0, 0.0);
		v3 = base + vec2(0.0, 1.0);
	}
}

// Three taps of the same image at three INDEPENDENT random UV offsets, one per
// hex vertex, blended by the barycentric weights.
//
// Why this kills the grid (a): the offset is constant inside a hex cell and
// uncorrelated between cells, so the image's own 4 m lattice is re-anchored
// every ~1.15 m at a random phase. There is no periodic function left to lock
// onto — the result is stationary but aperiodic.
//
// Why it also softens the seams (b): a tap's tile border only shows through
// with that tap's weight w_i, which is 1 only exactly at the hex vertex and
// 1/3 on average; the other two taps are continuous across that curve and
// dilute it. One full-contrast straight line every 4 m becomes three short,
// faint, differently placed fragments per hex cell. Attenuated and scattered
// is NOT removed — for that, use seam_blend.
//
// Variance restoration: a weighted mean of independent samples keeps only
// sqrt(dot(w, w)) of the original spread, which is why a naive stochastic
// blend looks milky in the middle of every hex triangle (w = 1/3 there, factor
// 0.577) — and that milkiness makes the hex grid itself visible. Heitz/Neyret
// fix it with a histogram-preserving operator needing a precomputed LUT, i.e.
// a fourth asset. The variance-preserving affine form below gets most of the
// way for free: it needs only the image mean, and the mean is the 1x1 mip.
vec3 sample_stochastic(sampler2D tex, vec3 mean, vec2 uv, vec2 ddx, vec2 ddy) {
	vec3 w;
	vec2 v1;
	vec2 v2;
	vec2 v3;
	tri_grid(uv * hex_scale, w, v1, v2, v3);

	vec3 c1 = tap(tex, uv + hash22(v1), ddx, ddy);
	vec3 c2 = tap(tex, uv + hash22(v2), ddx, ddy);
	vec3 c3 = tap(tex, uv + hash22(v3), ddx, ddy);

	vec3 col = w.x * c1 + w.y * c2 + w.z * c3;
	float norm = inversesqrt(max(dot(w, w), 1e-4));
	col = mean + (col - mean) * mix(1.0, norm, hex_contrast);
	return clamp(col, vec3(0.0), vec3(1.0));
}

// --- dispatcher ------------------------------------------------------------
// The mean is fetched HERE, not once up front, so a layer that is not blended
// at this pixel costs nothing at all. It is a 1x1 mip read from a constant
// address: permanently resident, effectively free.
vec3 ground(sampler2D tex, vec2 uv, vec2 ddx, vec2 ddy, vec2 world_xz) {
	if (anti_tile_mode <= 0) {
		return tap(tex, uv, ddx, ddy);
	}
	vec3 mean = textureLod(tex, vec2(0.5), LOD_MEAN).rgb;
	if (anti_tile_mode == 1) {
		return sample_cheap(tex, mean, uv, ddx, ddy, world_xz);
	}
	return sample_stochastic(tex, mean, uv, ddx, ddy);
}

// ---------------------------------------------------------------------------

// Wet ground (WeatherView): x = how wet, y = how full the puddles stand.
global uniform vec2 weather_wet;

// Rings of the drops in a puddle: every cell of the grid gets one drop per beat.
vec2 drop_rings(vec2 p) {
	vec2 cell = floor(p * 2.2);
	vec2 off = hash22(cell) * 0.5 + 0.25;
	float t = fract(TIME * 1.1 + hash12(cell + vec2(5.3, 1.7)));
	vec2 d = fract(p * 2.2) - off;
	float r = length(d);
	float ring = sin((r - t * 0.5) * 42.0) * smoothstep(0.09, 0.0, abs(r - t * 0.5)) * (1.0 - t);
	return d / max(r, 0.001) * ring;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vcol = COLOR.rgb;
}

void fragment() {
	vec2 top_uv = wpos.xz * uv_scale;
	// Gradients of the BASE uv, taken once in uniform control flow — every tap
	// below reuses them (see tap()). The two side planes get theirs here too,
	// so no derivative is ever taken inside a non-uniform branch.
	vec2 top_dx = dFdx(top_uv);
	vec2 top_dy = dFdy(top_uv);
	vec2 uv_x = wpos.zy * uv_scale;
	vec2 x_dx = dFdx(uv_x);
	vec2 x_dy = dFdy(uv_x);
	vec2 uv_z = wpos.xy * uv_scale;
	vec2 z_dx = dFdx(uv_z);
	vec2 z_dy = dFdy(uv_z);

	// Height blend, mirroring Terrain._color_for_height: sand below sand_top,
	// sand->grass over the first half of the band, grass->rock above
	// rock_bottom (over ~6 m).
	float sand_grass = clamp((wpos.y - sand_top) / max(rock_bottom - sand_top, 0.001) * 2.0, 0.0, 1.0);
	float grass_rock = clamp((wpos.y - rock_bottom) / 6.0, 0.0, 1.0);
	// Steep faces are rock at any height.
	grass_rock = max(grass_rock, 1.0 - smoothstep(slope_rock_start, slope_rock_end, wnormal.y));

	// mix(mix(sand, grass, a), rock, b) expanded into explicit weights. Same
	// value to the last bit, but now a layer with zero weight can be SKIPPED —
	// and a skipped layer is 1 to 3 taps not taken. On a Populous map most
	// pixels are a single layer, which is what pays for mode 1 / mode 2.
	float w_rock = grass_rock;
	float w_grass = (1.0 - grass_rock) * sand_grass;
	float w_sand = (1.0 - grass_rock) * (1.0 - sand_grass);

	vec3 col = vec3(0.0);
	if (w_sand > WEIGHT_EPS) {
		col += ground(sand_tex, top_uv, top_dx, top_dy, wpos.xz) * w_sand;
	}
	if (w_grass > WEIGHT_EPS) {
		col += ground(grass_tex, top_uv, top_dx, top_dy, wpos.xz) * w_grass;
	}
	if (w_rock > WEIGHT_EPS) {
		// Triplanar blend for rock only. The two side planes are skipped where
		// their weight vanishes — everywhere except actual cliffs. Without that,
		// mode 2 would cost 9 taps on every flat rock plateau.
		vec3 tw = pow(abs(wnormal), vec3(4.0));
		tw /= (tw.x + tw.y + tw.z);
		vec3 rock = vec3(0.0);
		if (tw.y > WEIGHT_EPS) {
			rock += ground(rock_tex, top_uv, top_dx, top_dy, wpos.xz) * tw.y;
		}
		if (tw.x > WEIGHT_EPS) {
			rock += ground(rock_tex, uv_x, x_dx, x_dy, wpos.zy) * tw.x;
		}
		if (tw.z > WEIGHT_EPS) {
			rock += ground(rock_tex, uv_z, z_dx, z_dy, wpos.xy) * tw.z;
		}
		col += rock * w_rock;
	}

	float tint_mix = vertex_color_mix;
	if (ground_tint_strength > 0.0) {
		float dust = ground_tint_strength * (1.0 - 0.6 * w_rock);
		// The ground textures sit around 0.20 luminance: 5.0 brings them back to 1.
		float lum = clamp(dot(col, vec3(0.299, 0.587, 0.114)) * 5.0, 0.35, 1.7);
		col = mix(col, ground_tint * lum, dust);
		tint_mix *= 1.0 - dust;
	}
	if (snow_height < SNOW_OFF) {
		float edge = snow_height + (vnoise(wpos.xz * 0.09) - 0.5) * snow_fade * 1.6;
		float w_snow = smoothstep(edge, edge + snow_fade, wpos.y)
				* smoothstep(snow_slope_min, snow_slope_max, wnormal.y);
		if (w_snow > WEIGHT_EPS) {
			col = mix(col, ground(snow_tex, top_uv, top_dx, top_dy, wpos.xz), w_snow);
			// The height tint (green, rock grey) must not shine through the snow.
			tint_mix *= 1.0 - w_snow;
		}
	}

	// Scorched ground over whatever lies underneath. `burn` is the cell level,
	// bilinearly filtered, so it already ramps over one cell at the border; the
	// noise turns that ramp into a ragged edge, and while the level falls the
	// threshold climbs through the noise — the grass, sand or rock returns in
	// growing patches. At level 1 the cover is complete whatever the noise says
	// (0.55 + 0.35 < 1).
	if (scorch_map_size > 0.0) {
		float burn = texture(scorch_map, wpos.xz / scorch_map_size).r;
		if (burn > 0.004) {
			float n = 0.6 * vnoise(wpos.xz * scorch_patch_scale)
					+ 0.4 * vnoise(wpos.xz * scorch_patch_scale * 3.1 + vec2(17.3, 5.9));
			float cover = smoothstep(n * 0.55, n * 0.55 + 0.35, burn);
			if (cover > WEIGHT_EPS) {
				vec3 burnt = ground(scorch_tex, top_uv, top_dx, top_dy, wpos.xz);
				col = mix(col, burnt, cover);
				// The height tint (green, sand yellow) must not shine through ash.
				tint_mix *= 1.0 - cover;
			}
		}
	}

	// Dunes: only on dry, flat sand, and only in dune fields (a slow noise) —
	// "ein paar Sandduenen", not every beach from end to end.
	if (dune_strength > 0.0 && w_sand > 0.25) {
		float field = smoothstep(0.30, 0.46, vnoise(wpos.xz / 23.0 + vec2(11.0, 4.0)));
		float dune_mask = field
				* smoothstep(0.25, 0.9, w_sand)
				* smoothstep(0.82, 0.94, wnormal.y)
				* smoothstep(sea_level + 0.25, sea_level + 0.65, wpos.y);
		if (dune_mask > 0.01) {
			const float STEP = 0.22;
			vec2 d0 = dune_field(wpos.xz);
			float hx = dune_field(wpos.xz + vec2(STEP, 0.0)).x;
			float hz = dune_field(wpos.xz + vec2(0.0, STEP)).x;
			float amount = dune_mask * min(dune_strength, 1.0);
			vec2 grad = vec2(hx - d0.x, hz - d0.x) / STEP * dune_height * dune_strength * dune_mask;
			vec3 n = normalize(vec3(wnormal.x - grad.x, wnormal.y, wnormal.z - grad.y));
			NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
			// The bent normal alone is too faint under a high sun, so the shape is
			// also painted in: the ramp brightens towards the crest (bleached, dry
			// sand), the slip face behind it lies in its own shade.
			col *= 1.0 + amount * (0.24 * d0.x * d0.x - 0.05 * (1.0 - d0.x) - 0.24 * d0.y);
		}
	}

	ALBEDO = col * mix(vec3(1.0), vcol, tint_mix);
	ROUGHNESS = 1.0;
	if (weather_wet.x > 0.0) {
		// Water fills the pores: darker and smoother. Rain runs off steep rock.
		float flat_ground = smoothstep(0.80, 0.97, wnormal.y);
		float puddle = smoothstep(0.56, 0.68, 0.7 * vnoise(wpos.xz / 3.4) + 0.3 * vnoise(wpos.xz / 1.1 + vec2(9.1, 4.7)))
				* smoothstep(0.965, 0.995, wnormal.y) * weather_wet.y;
		ALBEDO *= mix(1.0, 0.74, weather_wet.x) * mix(1.0, 0.72, puddle);
		ROUGHNESS = mix(1.0, mix(0.85, 0.6, flat_ground), weather_wet.x);
		ROUGHNESS = mix(ROUGHNESS, 0.14, puddle);
		if (puddle > 0.3) {
			vec2 rings = drop_rings(wpos.xz) * 0.22 * puddle;
			NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(rings.x, 1.0, rings.y)), 0.0)).xyz);
		}
	}
}
