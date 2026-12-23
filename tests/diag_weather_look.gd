extends SceneTree

## Look check of the weather (plans/10q_weather.md): one picture per kind and zoom of a
## small village on a real map. Needs a screen (NOT headless):
##
##   godot --path . -s res://tests/diag_weather_look.gd -- out=<folder> [map=island]
##       [mission=wolf_1] [kinds=sunny,fog,rain,storm] [booms=20,45,90] [reduced] [flash] [strike]
##
## Pictures: <folder>/<map>_<kind>_<boom>.jpg. `flash` adds a storm picture at the height
## of a sheet lightning, `strike` one of a bolt coming down in the village, `reduced` shows the reduced effects without saving the setting.
## The full-size window is not needed: the pictures are taken from the viewport.

# Loaded after the main scene: preloaded here, brave.tscn would come first in the ring
# brave.tscn -> hut.gd -> brave.tscn and leave a mission with empty scenes.
const HUT_PATH: String = "res://scenes/buildings/hut.tscn"
const UNIT_PATHS: Array[String] = ["res://scenes/units/brave.tscn",
	"res://scenes/units/warrior.tscn", "res://scenes/units/firewarrior.tscn"]
const HUTS: int = 6
const UNIT_COUNT: int = 70
## Frames to settle after a change (streaks, two fog-of-war refreshes).
const SETTLE: int = 12

var _out: String = "user://"
var _name: String = "island"
var _kinds: PackedStringArray = PackedStringArray(["sunny", "fog", "rain", "storm"])
var _booms: PackedStringArray = PackedStringArray(["20", "45", "90"])
var _flash: bool = false
var _strike: bool = false
var _main: Node = null
var _anchor: Vector3 = Vector3.ZERO
var _queue: Array = []
var _frame: int = 0
var _wait: int = -1


func _initialize() -> void:
	seed(7)
	var config: MatchConfig = null
	for arg in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		if arg.begins_with("out="):
			_out = value
		elif arg.begins_with("map="):
			_name = value
		elif arg.begins_with("mission="):
			_name = value
			config = MatchConfig.mission(StringName(value))
		elif arg.begins_with("kinds="):
			_kinds = value.split(",")
		elif arg.begins_with("booms="):
			_booms = value.split(",")
		elif arg == "reduced":
			GameSettings.preview_weather_reduced(true)
		elif arg == "flash":
			_flash = true
		elif arg == "strike":
			_strike = true
	if config == null:
		config = MatchConfig.skirmish(1, _name, [&"economic"] as Array[StringName])
	root.get_node("GameState").match_config = config
	change_scene_to_file("res://scenes/main.tscn")


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 5:
		_setup()
	if _frame < 50:
		return false
	if _wait < 0:
		if _queue.is_empty():
			quit(0)
			return true
		_show(_queue[0])
		_wait = SETTLE
		return false
	_wait -= 1
	if _wait == 2 and _queue[0][2] == "strike":
		_main._weather.strike_at(_anchor + Vector3(9.0, 0.0, 3.0))
	if _wait == 1 and _queue[0][2] == "flash":
		# The height of the flash, held for the picture.
		var view: WeatherView = _main.get_node("WeatherView")
		view._flash_power = 1.0
		view._flash_left = WeatherView.FLASH_TIME * 0.68
	if _wait == 0:
		var job: Array = _queue.pop_front()
		var file: String = "%s_%s_%s%s.jpg" % [_name, job[0], job[1], "_" + job[2] if job[2] != "" else ""]
		root.get_texture().get_image().save_jpg(_out.path_join(file), 0.92)
		print("Bild ", file)
		_wait = -1
	return false


func _setup() -> void:
	_main = current_scene
	var gs: Node = root.get_node("GameState")
	var nav: NavGrid = gs.nav_grid
	var director: MissionDirector = _main.get_node_or_null("MissionDirector") as MissionDirector
	var cell: Vector2i
	if director != null:
		director.skip_cutscene()
		cell = nav.world_to_cell(director.shaman().position)
	else:
		cell = MapGenerator.spawn_anchors(gs.terrain_data, gs.map_id, 2)[0]
	_anchor = nav.cell_to_world(cell)
	var huts: int = 0
	var units: int = 0
	for r in range(2, 30):
		for c in AIController.ring_cells(cell, r):
			if r >= 6 and huts < HUTS and (c.x + c.y) % 3 == 0 \
					and _main._tribe_commands.can_place_at(c, Hut.FOOTPRINT):
				if _main._building_manager.place(load(HUT_PATH), gs.tribes[0], c, 0, true) != null:
					huts += 1
			elif units < UNIT_COUNT and (c.x * 3 + c.y) % 4 == 0 and nav.is_cell_walkable(c):
				_main._unit_manager.spawn_unit(load(UNIT_PATHS[units % 3]), 0, nav.cell_to_world(c))
				units += 1
	_main.get_node("UI").visible = false
	for boom in _booms:
		for kind in _kinds:
			_queue.append([kind, boom, ""])
			if _flash and kind == "storm":
				_queue.append([kind, boom, "flash"])
			if _strike and kind == "storm":
				_queue.append([kind, boom, "strike"])
	var env: Environment = (_main.get_node("WorldEnvironment") as WorldEnvironment).environment
	print("Umgebungslicht: Quelle %d, Himmelsanteil %.2f, Energie %.2f" % [env.ambient_light_source,
		env.ambient_light_sky_contribution, env.ambient_light_energy])


func _show(job: Array) -> void:
	_main._weather.set_weather(Weather.IDS.find(StringName(job[0])) as Weather.Kind, 0.0)
	_main._camera_rig.input_locked = true
	_main._camera_rig.set_view(_anchor, float(job[1]))
