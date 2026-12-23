extends SceneTree

## What the weather costs on the GPU and CPU (plans/10q_weather.md): the real main scene,
## paused, with a village and 350 units, every kind in turn against sunny. Needs a screen
## (NOT headless); takes about a minute:
##
##   godot --path . -s res://tests/benchmark_weather.gd -- [booms=20,45,90] [reduced]
##
## The kinds take turns over several rounds and the medians are compared, so a drifting
## clock of the graphics chip hits all of them alike.

# Loaded after the main scene: preloaded here, brave.tscn would come first in the ring
# brave.tscn -> hut.gd -> brave.tscn and leave a mission with empty scenes.
const HUT_PATH: String = "res://scenes/buildings/hut.tscn"
const UNIT_PATHS: Array[String] = ["res://scenes/units/brave.tscn",
	"res://scenes/units/warrior.tscn", "res://scenes/units/firewarrior.tscn"]
const HUTS: int = 20
const UNIT_COUNT: int = 350
const ROUNDS: int = 3
const SKIP: int = 12
const TAKE: int = 30

var _booms: PackedStringArray = PackedStringArray(["20", "45", "90"])
var _main: Node = null
var _anchor: Vector3 = Vector3.ZERO
var _queue: Array = []
var _frame: int = 0
var _n: int = 0
var _gpu: Dictionary = {}
var _cpu: Dictionary = {}


func _initialize() -> void:
	seed(7)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("booms="):
			_booms = arg.trim_prefix("booms=").split(",")
		elif arg == "reduced":
			GameSettings.preview_weather_reduced(true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.get_node("GameState").match_config = MatchConfig.skirmish(1, "island",
		[&"economic"] as Array[StringName])
	change_scene_to_file("res://scenes/main.tscn")
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 5:
		_setup()
	if _frame < 60:
		return false
	if _queue.is_empty():
		_report()
		quit(0)
		return true
	var job: Array = _queue[0]
	if _n == 0:
		_main._weather.set_weather(job[0], 0.0)
		_main._camera_rig.set_view(_anchor, float(job[1]))
	_n += 1
	if _n > SKIP:
		var rid: RID = root.get_viewport_rid()
		var key: String = "%s_%d" % [job[1], job[0]]
		_gpu.get_or_add(key, []).append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		_cpu.get_or_add(key, []).append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
	if _n >= SKIP + TAKE:
		_n = 0
		_queue.pop_front()
	return false


func _setup() -> void:
	_main = current_scene
	var gs: Node = root.get_node("GameState")
	var nav: NavGrid = gs.nav_grid
	var cell: Vector2i = MapGenerator.spawn_anchors(gs.terrain_data, gs.map_id, 2)[0]
	_anchor = nav.cell_to_world(cell)
	var huts: int = 0
	var units: int = 0
	for r in range(2, 40):
		for c in AIController.ring_cells(cell, r):
			if r >= 6 and huts < HUTS and (c.x + c.y) % 3 == 0 \
					and _main._tribe_commands.can_place_at(c, Hut.FOOTPRINT):
				if _main._building_manager.place(load(HUT_PATH), gs.tribes[0], c, 0, true) != null:
					huts += 1
			elif units < UNIT_COUNT and nav.is_cell_walkable(c):
				_main._unit_manager.spawn_unit(load(UNIT_PATHS[units % 3]), 0, nav.cell_to_world(c))
				units += 1
	_main.get_node("UI").visible = false
	_main._camera_rig.input_locked = true
	# The world stands still, only the weather view goes on (rain, lightning).
	_main.process_mode = Node.PROCESS_MODE_DISABLED
	_main.get_node("WeatherView").process_mode = Node.PROCESS_MODE_ALWAYS
	_main._camera_rig.process_mode = Node.PROCESS_MODE_ALWAYS
	for round_i in range(ROUNDS):
		for boom in _booms:
			for kind in range(Weather.IDS.size()):
				_queue.append([kind, boom])


func _median(values: Array) -> float:
	values.sort()
	return values[values.size() / 2]


func _report() -> void:
	print("Fenster %s, %d Einheiten" % [root.size, _main._unit_manager.units.size()])
	for boom in _booms:
		var gpu0: float = _median(_gpu["%s_0" % boom])
		var cpu0: float = _median(_cpu["%s_0" % boom])
		for kind in range(Weather.IDS.size()):
			var g: float = _median(_gpu["%s_%d" % [boom, kind]])
			var c: float = _median(_cpu["%s_%d" % [boom, kind]])
			print("Abstand %3s  %-7s GPU %6.2f ms (%+.2f)   Render-CPU %5.2f ms (%+.2f)" % [
				boom, Weather.NAMES[kind], g, g - gpu0, c, c - cpu0])
