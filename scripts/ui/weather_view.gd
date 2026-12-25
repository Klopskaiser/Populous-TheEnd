class_name WeatherView extends Node3D

## What the weather looks and sounds like (2026-12-23, plans/10q_weather.md). Weather holds
## the state; this node turns its shares into light, haze, rain, wet ground and wind. Not
## created headless (Main).
##
## - Light: ambient light and sun of the MAP times the factors of LOOKS. Nothing is
##   replaced, so the volcano world and the Dornwildnis keep their own mood. The scene takes
##   its ambient light from the dark space sky, so clouds and fog mix in some of the ambient
##   COLOUR (`diffuse`): soft light from everywhere, readable without the sun.
## - Unshaded sprites (units, animals, waterfall, swarm, tornado) know no light: they
##   multiply with the global shader value `weather_tint`. Flames, lava, fireballs and
##   markers do not, they shine by themselves.
## - Ground: `weather_wet` (x = wet, y = puddles) darkens and polishes the terrain,
##   `weather_wind` moves the grass (1 = as always).
## - Haze: a full-screen quad (weather_fog.gdshader) drawn just before the fog of war.
## - Rain: one MultiMesh (weather_rain.gdshader).
## - Storm: sheet lightning (light only, no damage) and thunder. Its times come from an own
##   random generator: the look must not touch the stream of the simulation. The bolts that
##   do strike are the simulation's (Weather.struck), here they only light up the sky.
##
## The global shader values outlive the match, so they are reset when this node leaves.
## Everything heavier is only built once the weather first turns bad.

const TINT: StringName = &"weather_tint"
const WET: StringName = &"weather_wet"
const WIND: StringName = &"weather_wind"

const FOG_SHADER: Shader = preload("res://shaders/weather_fog.gdshader")
const RAIN_SHADER: Shader = preload("res://shaders/weather_rain.gdshader")

## Per Weather.Kind. ambient, sun = colour factors; ambient_energy, sun_energy, shadow =
## factors on the map's own values; tint = factor on the unshaded sprites; fog = opacity of
## the haze; rain = share of MAX_STREAKS; slant = sideways per metre of fall; diffuse =
## share of the ambient colour instead of the sky.
## The map's sun is bluish already (WorldLook.sun_color, 2026-12-25): the clouds dim it and add
## hardly any blue of their own.
const LOOKS: Array[Dictionary] = [
	{   # SUNNY: the map as it is.
		"ambient": Color(1.0, 1.0, 1.0), "ambient_energy": 1.0,
		"sun": Color(1.0, 1.0, 1.0), "sun_energy": 1.0, "shadow": 1.0,
		"tint": Color(1.0, 1.0, 1.0), "fog": 0.0, "fog_color": Color(0.74, 0.79, 0.84),
		"rain": 0.0, "slant": 0.0, "wet": 0.0, "wind": 1.0, "diffuse": 0.0,
	},
	{   # FOG
		"ambient": Color(1.05, 1.04, 1.0), "ambient_energy": 1.05,
		"sun": Color(1.10, 1.06, 1.0), "sun_energy": 0.49, "shadow": 0.45,
		"tint": Color(0.94, 0.94, 0.89), "fog": 0.25, "fog_color": Color(0.72, 0.77, 0.82),
		"rain": 0.0, "slant": 0.0, "wet": 0.0, "wind": 0.7, "diffuse": 0.22,
	},
	{   # RAIN
		"ambient": Color(0.90, 0.94, 0.98), "ambient_energy": 0.98,
		"sun": Color(1.0, 0.99, 1.0), "sun_energy": 0.46, "shadow": 0.6,
		"tint": Color(0.89, 0.895, 0.88), "fog": 0.0, "fog_color": Color(0.55, 0.61, 0.68),
		"rain": 0.5, "slant": 0.12, "wet": 1.0, "wind": 1.5, "diffuse": 0.13,
	},
	{   # STORM
		"ambient": Color(0.78, 0.84, 0.95), "ambient_energy": 0.92,
		"sun": Color(0.92, 0.92, 1.0), "sun_energy": 0.30, "shadow": 0.5,
		"tint": Color(0.76, 0.78, 0.81), "fog": 0.14, "fog_color": Color(0.42, 0.47, 0.55),
		"rain": 1.0, "slant": 0.6, "wet": 1.0, "wind": 3.6, "diffuse": 0.09,
	},
]

const MAX_STREAKS: int = 6000
## Metres per second the rain falls, and the wind's direction on the ground (the grass
## sways the same way).
const FALL_SPEED: float = 26.0
const WIND_DIR: Vector2 = Vector2(0.8, 0.6)
## The rain falls from this height above the sea: seen from far away it stays over the disc.
const CLOUD_HEIGHT: float = 24.0
## Width of the box of rain per metre of camera distance, and its least width. Further away
## than STREAK_DISTANCE the streaks grow with the distance, else they fall below a pixel.
const BOX_PER_DISTANCE: float = 2.2
const BOX_MIN: float = 56.0
const STREAK_DISTANCE: float = 36.0
const STREAK_SIZE: Vector2 = Vector2(1.3, 0.035)
const STREAK_SEED: int = 0x5A17
## Below this share an effect is switched off.
const MIN_SHARE: float = 0.004
## Sheet lightning: seconds between two flashes, its length, how much it adds to the light
## and how long the thunder takes to follow.
const FLASH_PAUSE_MIN: float = 7.0
const FLASH_PAUSE_MAX: float = 18.0
const FLASH_TIME: float = 0.55
const FLASH_SUN: float = 1.1
const FLASH_AMBIENT: float = 0.7
const FLASH_TINT: float = 0.45
const THUNDER_DELAY_MIN: float = 0.6
const THUNDER_DELAY_MAX: float = 2.8
const FLASH_SEED: int = 0x57024
## Rain or wind louder than this share is heard.
const SOUND_SHARE: float = 0.35

var _weather: Weather = null
var _world_env: WorldEnvironment = null
var _env: Environment = null
var _sun: DirectionalLight3D = null
var _disc_center: Vector2 = Vector2.ZERO
var _disc_radius: float = 0.0

var _base_ambient: Color = Color.WHITE
var _base_ambient_energy: float = 1.0
var _base_sky: float = 1.0
var _base_sun: Color = Color.WHITE
var _base_sun_energy: float = 1.0
var _base_shadow: float = 1.0
var _base_tint: Color = Color.WHITE

var _fog_quad: MeshInstance3D = null
var _fog_material: ShaderMaterial = null
var _rain: MultiMeshInstance3D = null
var _rain_material: ShaderMaterial = null
## Way the rain has fallen so far (metres, see the shader).
var _fallen: Vector3 = Vector3.ZERO

var _shown: PackedFloat32Array = PackedFloat32Array()
var _shown_reduced: bool = false
var _look: Dictionary = {}
var _flash_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _next_flash: float = FLASH_PAUSE_MIN
var _flash_left: float = 0.0
var _flash_power: float = 0.0
var _flash_shown: float = 0.0
var _thunder_in: float = -1.0
## Where the loops play from: goes with the camera.
var _ear: Node3D = null
var _loops_on: Dictionary = {}   # loop name -> true


func setup(weather: Weather, world_env: WorldEnvironment, sun: DirectionalLight3D,
		disc_center: Vector2, disc_radius: float, look: WorldLook = null) -> void:
	_weather = weather
	_weather.struck.connect(_on_struck)
	_world_env = world_env
	_sun = sun
	_disc_center = disc_center
	_disc_radius = disc_radius
	_flash_rng.seed = FLASH_SEED
	_reset_globals()
	if look != null:
		_light_star(look)
	refresh()


## The light of the map's sun (WorldLook), before any weather.
func _light_star(look: WorldLook) -> void:
	if _sun != null:
		_sun.light_color = look.sun_color
		_sun.light_energy = look.sun_energy
	_base_tint = look.sprite_tint
	RenderingServer.global_shader_parameter_set(TINT,
		Vector3(_base_tint.r, _base_tint.g, _base_tint.b))


func _exit_tree() -> void:
	_reset_globals()


static func _reset_globals() -> void:
	RenderingServer.global_shader_parameter_set(TINT, Vector3.ONE)
	RenderingServer.global_shader_parameter_set(WET, Vector2.ZERO)
	RenderingServer.global_shader_parameter_set(WIND, 1.0)


func _process(delta: float) -> void:
	if _weather == null:
		return
	refresh()
	if _env == null:
		return   # never been anything but sunny
	# The time-lapse (F10) must not turn the rain into a blur.
	var real: float = delta / maxf(Engine.time_scale, 0.001)
	if _rain != null and _rain.visible:
		_fallen += _fall_direction() * FALL_SPEED * real
		_rain_material.set_shader_parameter(&"fallen", _fallen)
		_place_rain()
	_tick_lightning(real)
	_tick_sound()


# --- Shares -> look -----------------------------------------------------------------------

## Weighted mean of the LOOKS. Colour of the haze and slant of the rain count only by how
## much haze or rain their kind brings, otherwise the clear kinds would water them down.
static func mixed_look(weights: PackedFloat32Array) -> Dictionary:
	var out: Dictionary = {}
	for key in ["ambient", "sun", "tint", "fog_color"]:
		out[key] = Color(0.0, 0.0, 0.0, 0.0)   # the shares bring the alpha back to 1
	for key in ["ambient_energy", "sun_energy", "shadow", "fog", "rain", "slant", "wet", "wind",
			"diffuse"]:
		out[key] = 0.0
	for i in range(LOOKS.size()):
		var w: float = weights[i]
		if w <= 0.0:
			continue
		var look: Dictionary = LOOKS[i]
		for key in ["ambient", "sun", "tint"]:
			out[key] += (look[key] as Color) * w
		for key in ["ambient_energy", "sun_energy", "shadow", "fog", "rain", "wet", "wind",
				"diffuse"]:
			out[key] += float(look[key]) * w
		out["fog_color"] += (look["fog_color"] as Color) * (w * float(look["fog"]))
		out["slant"] += float(look["slant"]) * w * float(look["rain"])
	if out["fog"] > 0.0:
		out["fog_color"] = (out["fog_color"] as Color) / float(out["fog"])
	if out["rain"] > 0.0:
		out["slant"] = float(out["slant"]) / float(out["rain"])
	return out


## Shows the present weather; does nothing while it has not changed.
func refresh() -> void:
	var reduced: bool = GameSettings.weather_reduced()
	if _weather.weights == _shown and reduced == _shown_reduced:
		return
	_shown = _weather.weights.duplicate()
	_shown_reduced = reduced
	if _env == null and _shown[Weather.Kind.SUNNY] >= 1.0:
		return
	_ensure_built()
	_look = mixed_look(_shown)
	_apply_light()
	var wet: float = _look["wet"]
	RenderingServer.global_shader_parameter_set(WET, Vector2(wet, 0.0 if reduced else wet))
	RenderingServer.global_shader_parameter_set(WIND, float(_look["wind"]))
	_apply_fog()
	_apply_rain(reduced)


## Light and sprite tint, with the flash of a sheet lightning on top.
func _apply_light() -> void:
	var f: float = _flash_shown
	_env.ambient_light_color = _base_ambient * (_look["ambient"] as Color)
	_env.ambient_light_energy = _base_ambient_energy * (float(_look["ambient_energy"])
		+ FLASH_AMBIENT * f)
	_env.ambient_light_sky_contribution = _base_sky * (1.0 - float(_look["diffuse"]))
	if _sun != null:
		_sun.light_color = _base_sun * (_look["sun"] as Color)
		_sun.light_energy = _base_sun_energy * (float(_look["sun_energy"]) + FLASH_SUN * f)
		_sun.shadow_opacity = _base_shadow * float(_look["shadow"])
	var tint: Color = _base_tint * (_look["tint"] as Color)
	RenderingServer.global_shader_parameter_set(TINT,
		Vector3(tint.r, tint.g, tint.b) * (1.0 + FLASH_TINT * f))


func _apply_fog() -> void:
	var amount: float = _look["fog"]
	_fog_quad.visible = amount > MIN_SHARE
	if _fog_quad.visible:
		_fog_material.set_shader_parameter(&"amount", amount)
		_fog_material.set_shader_parameter(&"color", _look["fog_color"])


func _apply_rain(reduced: bool) -> void:
	var share: float = _look["rain"]
	_rain.visible = share > MIN_SHARE
	if _rain.visible:
		_rain.multimesh.visible_instance_count = int(float(MAX_STREAKS) * share
			* (0.5 if reduced else 1.0))
		_rain_material.set_shader_parameter(&"fall_dir", _fall_direction())


## Puts the box of rain over the ground in the middle of the view.
func _place_rain() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var from: Vector3 = camera.global_position
	var ahead: Vector3 = -camera.global_basis.z
	var way: float = 2.0 * _disc_radius
	if ahead.y < -0.05:
		way = clampf((TerrainData.SEA_LEVEL - from.y) / ahead.y, 0.0, way)
	var at: Vector3 = from + ahead * way
	var width: float = clampf(way * BOX_PER_DISTANCE, BOX_MIN, maxf(2.0 * _disc_radius, BOX_MIN))
	if width >= 2.0 * _disc_radius:
		at = Vector3(_disc_center.x, 0.0, _disc_center.y)   # the whole disc fits in
	at.y = TerrainData.SEA_LEVEL + CLOUD_HEIGHT * 0.5
	_rain_material.set_shader_parameter(&"centre", at)
	_rain_material.set_shader_parameter(&"box", Vector3(width, CLOUD_HEIGHT, width))
	_rain_material.set_shader_parameter(&"streak",
		STREAK_SIZE * maxf(way / STREAK_DISTANCE, 1.0))


func _fall_direction() -> Vector3:
	var slant: float = _look["slant"]
	return Vector3(WIND_DIR.x * slant, -1.0, WIND_DIR.y * slant).normalized()


# --- Building -----------------------------------------------------------------------------

func _ensure_built() -> void:
	if _env != null:
		return
	# The scene's environment is shared by every match of the session: change a copy.
	_env = _world_env.environment.duplicate() as Environment
	_world_env.environment = _env
	_base_ambient = _env.ambient_light_color
	_base_ambient_energy = _env.ambient_light_energy
	_base_sky = _env.ambient_light_sky_contribution
	if _sun != null:
		_base_sun = _sun.light_color
		_base_sun_energy = _sun.light_energy
		_base_shadow = _sun.shadow_opacity
	_ear = Node3D.new()
	_ear.name = "Ear"
	add_child(_ear)
	_build_fog()
	_build_rain()


func _build_fog() -> void:
	_fog_material = ShaderMaterial.new()
	_fog_material.shader = FOG_SHADER
	# After every transparent pass, before the fog of war (RENDER_PRIORITY_MAX).
	_fog_material.render_priority = Material.RENDER_PRIORITY_MAX - 1
	_fog_material.set_shader_parameter(&"sea_y", TerrainData.SEA_LEVEL)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_fog_quad = MeshInstance3D.new()
	_fog_quad.name = "WeatherFog"
	_fog_quad.mesh = quad
	_fog_quad.material_override = _fog_material
	_make_global(_fog_quad)


func _build_rain() -> void:
	_rain_material = ShaderMaterial.new()
	_rain_material.shader = RAIN_SHADER
	_rain_material.render_priority = Material.RENDER_PRIORITY_MAX - 2
	_rain_material.set_shader_parameter(&"disc_center", _disc_center)
	_rain_material.set_shader_parameter(&"disc_radius", _disc_radius)
	_rain_material.set_shader_parameter(&"sea_y", TerrainData.SEA_LEVEL)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = MAX_STREAKS
	# Own generator: the look must not touch the stream of the simulation. (An even sequence
	# shows as rows from far away.)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = STREAK_SEED
	for i in range(MAX_STREAKS):
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_rain = MultiMeshInstance3D.new()
	_rain.name = "WeatherRain"
	_rain.multimesh = mm
	_rain.material_override = _rain_material
	_make_global(_rain)


## The shaders place these on the screen or around the camera: never cull them.
func _make_global(node: GeometryInstance3D) -> void:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-1.0e5, -1.0e5, -1.0e5), Vector3(2.0e5, 2.0e5, 2.0e5))
	node.visible = false
	add_child(node)


# --- Sheet lightning ------------------------------------------------------------------------

func _tick_lightning(delta: float) -> void:
	if _thunder_in >= 0.0:
		_thunder_in -= delta
		if _thunder_in < 0.0:
			_play_thunder()
	if _shown[Weather.Kind.STORM] > 0.6 and not _shown_reduced:
		_next_flash -= delta
		if _next_flash <= 0.0:
			_next_flash = _flash_rng.randf_range(FLASH_PAUSE_MIN, FLASH_PAUSE_MAX)
			flash(_flash_rng.randf_range(0.6, 1.0))
	if _flash_left > 0.0 or _flash_shown > 0.0:
		_flash_left = maxf(_flash_left - delta, 0.0)
		_flash_shown = _flash_power * flash_curve(1.0 - _flash_left / FLASH_TIME)
		_apply_light()


## A real bolt: the beam brings its own thunderclap, so only the light.
func _on_struck(_at: Vector3) -> void:
	if _env != null and not _shown_reduced:
		_flash_power = 0.8
		_flash_left = FLASH_TIME


## Lights the world up once and lets the thunder follow.
func flash(power: float) -> void:
	_flash_power = power
	_flash_left = FLASH_TIME
	_thunder_in = _flash_rng.randf_range(THUNDER_DELAY_MIN, THUNDER_DELAY_MAX)


## Brightness over the flash (t 0..1): a short first beat, then the main one dying away.
static func flash_curve(t: float) -> float:
	if t <= 0.0 or t >= 1.0:
		return 0.0
	var first: float = 0.55 * smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.08, 0.2, t))
	var main: float = smoothstep(0.24, 0.32, t) * pow(1.0 - smoothstep(0.32, 1.0, t), 2.0)
	return maxf(first, main)


# --- Sound (silent until the files exist, assets/README.md) ----------------------------------

func _play_thunder() -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(&"weather_thunder", _ear.global_position, 0, AudioSlots.PRIO_IMPORTANT)


func _tick_sound() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		_ear.global_position = camera.global_position
	_set_loop(&"weather_rain_loop", float(_look["rain"]) > SOUND_SHARE)
	_set_loop(&"weather_wind_loop", _shown[Weather.Kind.STORM] > SOUND_SHARE)


func _set_loop(loop: StringName, on: bool) -> void:
	if _loops_on.has(loop) == on:
		return
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio == null:
		return
	if on:
		_loops_on[loop] = true
		audio.start_loop(loop, _ear)
	else:
		_loops_on.erase(loop)
		audio.stop_loop(loop, _ear)
