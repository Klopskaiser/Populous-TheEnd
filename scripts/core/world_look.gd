class_name WorldLook extends RefCounted

## How a map LOOKS apart from its heights (2026-12-10, the volcano world): the sea,
## the waterfall at the rim, the minimap's water, the sky and the ferns of the ground decor. Every map but the
## volcano world uses the defaults — the Populous blue and the plain starfield.
##
## Read by Terrain (sea), TerrainRim (waterfall), Minimap and Main (sky). The
## values are look only; nothing in the simulation asks for them.

## The sea's colour pair (water.gdshader / waterfall.gdshader `deep` and `crest`).
var water_deep: Color = Terrain.COLOR_WATER
var water_crest: Color = Terrain.COLOR_WATER_HIGHLIGHT
## Colour map the sea takes its colour from (under assets/, "" = none: the sea
## is `water_deep`/`water_crest` with the grey detail map).
var water_tint_texture: String = ""
## The light the waterfall glows with where it thins out.
var waterfall_glow: Color = Color(0.55, 0.80, 1.0)
## Minimap water, shallow and deep.
var minimap_water: Color = Minimap.COLOR_WATER
var minimap_water_deep: Color = Minimap.COLOR_WATER_DEEP
## Panorama the starfield adds its clouds from (under assets/, "" = the
## procedural nebula only).
var sky_texture: String = ""
## Starfield uniforms that differ from the shader's defaults.
var sky_params: Dictionary = {}
## Fern sites per cell of map area for the ground decor (GroundDecor.fern_density,
## 2026-12-21); 0 = no ferns. A site carries one to four ferns in a patch.
var fern_density: float = 0.0
## Mushroom sites per cell of map area (GroundDecor.mushroom_density, 2026-12-21).
var mushroom_density: float = 0.0
## Skirmish map whose zones the mushrooms keep to, one group per site (MapFlora,
## 2026-12-22); "" = all over the map, up to three groups.
var mushroom_zones: String = ""
## Height (metres) from which snow lies on the ground (terrain shader, 2026-12-21);
## NO_SNOW = none.
const NO_SNOW: float = 9000.0
var snow_height: float = NO_SNOW
## Herds of neutral animals (hinds and stags, monkeys) per cell of disc area
## (AnimalManager.herd_count, 2026-12-21); 0 = none. Unlike the rest of the look, the
## animals live in the simulation (they move and flee), but they change nothing in it.
## Missions use it as it is; skirmish maps carry Balance.ANIMAL_DENSITY_SKIRMISH, used
## only when the match turns animals on (MatchConfig.animals, prepared, off for now).
var animal_density: float = 0.0
## Colour the open ground (sand and grass, not the bare rock) is drawn toward, and how
## strongly (terrain shader, grass tufts, minimap; 2026-12-22, the dusty Spanwelt).
## Strength 0 = the textures as they are.
var ground_tint: Color = Color.WHITE
var ground_tint_strength: float = 0.0
## Light of the blue star every world circles (user spec 2026-12-25: a little cooler, not
## blue): colour and energy of the "Sun" of the main scene. The energy makes up for the red
## and green the colour takes away, so the ground stays as bright as under white light.
## The scene's environment adds a tenth of its bluish ambient colour, so shadows are not black.
var sun_color: Color = Color(0.76, 0.86, 1.0)
var sun_energy: float = 1.37
## Its share on the unshaded sprites (factor in linear light, WeatherView): weaker than on
## the ground, skin and tribe colours have to stay what they are.
var sprite_tint: Color = Color(0.88, 0.95, 1.08)


static func for_map(map_id: String) -> WorldLook:
	var look: WorldLook = WorldLook.new()
	if map_id == MapGenerator.VOLCANO_WORLD:
		# Blood-red sea under a purple and red star nebula.
		look._soften_sun()
		look.water_deep = Color(0.23, 0.0, 0.012)
		look.water_crest = Color(0.40, 0.012, 0.02)
		look.water_tint_texture = "textures/terrain/water_blood.png"
		look.waterfall_glow = Color(1.0, 0.42, 0.34)
		look.minimap_water = Color(0.52, 0.05, 0.07)
		look.minimap_water_deep = Color(0.26, 0.01, 0.03)
		look.sky_texture = "textures/sky/nebula_crimson.png"
		look.sky_params = {
			"sky_top": Color(0.020, 0.006, 0.030),
			"sky_bottom": Color(0.045, 0.012, 0.040),
			# The procedural clouds step back: the panorama carries the nebula.
			"nebula": Color(0.16, 0.03, 0.14),
			"nebula_strength": 0.30,
		}
	elif map_id == WorldDornwildnis.MAP_ID:
		# Campaign I.1 (2026-12-20): the pond dark and green under a dim teal nebula.
		look.water_deep = Color(0.02, 0.10, 0.09)
		look.water_crest = Color(0.08, 0.24, 0.20)
		look.waterfall_glow = Color(0.45, 0.85, 0.70)
		look.minimap_water = Color(0.10, 0.34, 0.30)
		look.minimap_water_deep = Color(0.04, 0.18, 0.16)
		look.sky_params = {
			"sky_top": Color(0.004, 0.016, 0.020),
			"sky_bottom": Color(0.010, 0.040, 0.036),
			"nebula": Color(0.05, 0.20, 0.15),
			"nebula_strength": 0.55,
		}
		# Forest floor (2026-12-21): ferns in patches between the trees.
		look.fern_density = 0.02
		# ... and mushrooms in smaller patches (boletes, honey fungus, fly agarics).
		look.mushroom_density = 0.008
		# Snow on the high peaks of the Dornkamm only (crests reach 30 to 36 m).
		look.snow_height = 27.0
		# Animals (2026-12-21): about a dozen herds of deer and monkeys in the forest.
		look.animal_density = 0.00018
	elif map_id == WorldSpanwelt.MAP_ID:
		# Campaign I.2 (2026-12-22): pale, dusty ground under an amber haze.
		look._soften_sun()
		look.ground_tint = Color(0.60, 0.48, 0.31)
		look.ground_tint_strength = 0.8
		look.sky_params = {
			"sky_top": Color(0.022, 0.014, 0.010),
			"sky_bottom": Color(0.060, 0.036, 0.018),
			"nebula": Color(0.30, 0.17, 0.06),
			"nebula_strength": 0.50,
		}
	elif map_id == WorldNebeltal.MAP_ID:
		# Campaign I.3 (2026-12-23): cool green, a clear pond under a pale blue nebula.
		look.ground_tint = Color(0.30, 0.42, 0.34)
		look.ground_tint_strength = 0.25
		look.water_deep = Color(0.03, 0.12, 0.20)
		look.water_crest = Color(0.14, 0.32, 0.40)
		look.sky_params = {
			"sky_top": Color(0.010, 0.016, 0.028),
			"sky_bottom": Color(0.028, 0.042, 0.062),
			"nebula": Color(0.12, 0.18, 0.28),
			"nebula_strength": 0.45,
		}
		look.fern_density = 0.02
		look.mushroom_density = 0.006
		look.animal_density = 0.00012
	elif map_id == WorldFurtwacht.MAP_ID:
		# Campaign I.4 (2026-12-23): warm grassland, a clear mountain river, snow on the peak.
		look.ground_tint = Color(0.42, 0.44, 0.22)
		look.ground_tint_strength = 0.22
		look.water_deep = Color(0.02, 0.13, 0.27)
		look.water_crest = Color(0.10, 0.34, 0.50)
		look.minimap_water = Color(0.20, 0.50, 0.66)
		look.minimap_water_deep = Color(0.06, 0.26, 0.46)
		look.sky_params = {
			"sky_top": Color(0.008, 0.014, 0.034),
			"sky_bottom": Color(0.022, 0.038, 0.074),
			"nebula": Color(0.10, 0.18, 0.34),
			"nebula_strength": 0.42,
		}
		look.fern_density = 0.010
		look.mushroom_density = 0.003
		look.snow_height = 28.0
		look.animal_density = 0.00008
	elif map_id == WorldDornenwelt.MAP_ID:
		# Campaign I.5 (2026-12-24): dry grass, sun-bleached earth, a dull violet nebula.
		look.ground_tint = Color(0.68, 0.58, 0.33)
		look.ground_tint_strength = 0.55
		look.sky_params = {
			"sky_top": Color(0.016, 0.010, 0.026),
			"sky_bottom": Color(0.044, 0.028, 0.052),
			"nebula": Color(0.22, 0.13, 0.28),
			"nebula_strength": 0.45,
		}
		look.animal_density = 0.00005
	elif map_id == WorldKahleHoehe.MAP_ID:
		# Campaign I.6 (2026-12-24): bare grey rock, withered grass in the hollow, a cold sky.
		look.ground_tint = Color(0.50, 0.47, 0.35)
		look.ground_tint_strength = 0.5
		look.sky_params = {
			"sky_top": Color(0.010, 0.012, 0.018),
			"sky_bottom": Color(0.030, 0.036, 0.048),
			"nebula": Color(0.13, 0.16, 0.22),
			"nebula_strength": 0.40,
		}
	elif map_id in MapGenerator.map_ids():
		# Skirmish maps (2026-12-21): used with MatchConfig.animals (on by default).
		look.animal_density = Balance.ANIMAL_DENSITY_SKIRMISH
	if map_id in MapGenerator.map_ids():
		look.mushroom_density = float(MapFlora.plan(map_id)["mushrooms"])
		look.mushroom_zones = map_id
	return look


## Worlds with a warm mood of their own (red nebula, amber dust) take less of the blue.
func _soften_sun() -> void:
	sun_color = Color(0.82, 0.90, 1.0)
	sun_energy = 1.25
	sprite_tint = Color(0.90, 0.97, 1.06)


## Sets the starfield material up for this look. Every uniform a look may touch is
## written (null = the shader's default): the material is a sub-resource of the
## main scene and shared by every match of the session.
func apply_sky(material: ShaderMaterial) -> void:
	if material == null:
		return
	for key in ["sky_top", "sky_bottom", "nebula", "nebula_strength",
			"star_density", "star_brightness", "nebula_tex_strength"]:
		material.set_shader_parameter(key, sky_params.get(key))
	var tex: Texture2D = AssetLibrary.texture(sky_texture) if sky_texture != "" else null
	material.set_shader_parameter("nebula_tex", tex)
	material.set_shader_parameter("use_nebula_tex", tex != null)
