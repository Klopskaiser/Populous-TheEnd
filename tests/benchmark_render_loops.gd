extends SceneTree

## Cost of the per-unit render loops (UnitRenderer transform pass, StatusFxRenderer,
## StarsRenderer, WaterFxRenderer). Since 2026-12-12 they redo their pass only after a new
## 30 Hz simulation step (and, for the icons, a turned camera); render frames in between
## skip it. This harness prints what ONE full pass costs and what a skipped frame costs —
## at 60 fps every second frame is a skip, at 144 fps about four in five.
##
## NOT part of the test suite. Run with:
##   godot --headless -s res://tests/benchmark_render_loops.gd

const BENCH_SEED: int = 20261212
const UNITS: int = 3000
const FIELD_HALF: float = 60.0
const PASSES: int = 40

const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")

var _um: UnitManager
var _ur: UnitRenderer
var _fx: StatusFxRenderer
var _stars: StarsRenderer
var _water: WaterFxRenderer
var _frames: int = 0


func _initialize() -> void:
	seed(BENCH_SEED)
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	# Four tribes: one tribe holds at most Balance.TRIBE_MAX_UNITS (1000).
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1), Tribe.new(2), Tribe.new(3)]
	_um = UnitManager.new()
	_um.setup(td, nav, tribes)
	_ur = UnitRenderer.new()
	root.add_child(_ur)
	_um.unit_renderer = _ur
	root.add_child(_um)
	_um.set_physics_process(false)
	var c: float = float(td.size) * 0.5
	var camera: Camera3D = Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(Vector3(c, 37, c + 30), Vector3(c, 5, c))
	camera.current = true
	_fx = StatusFxRenderer.new()
	root.add_child(_fx)
	_fx.setup(_um)
	_stars = StarsRenderer.new()
	root.add_child(_stars)
	_stars.setup(_um)
	_water = WaterFxRenderer.new()
	root.add_child(_water)
	_water.setup(_um)


func _spawn() -> void:
	var c: float = float(_um.terrain_data.size) * 0.5
	for i in range(UNITS):
		var u: Unit = _um.spawn_unit(WARRIOR_SCENE, i % 4, Vector3(
			c + randf_range(-FIELD_HALF, FIELD_HALF), 5.0, c + randf_range(-FIELD_HALF, FIELD_HALF)))
		if i % 20 == 0:
			u._burn_time = 9999.0   # a few icons, as in a fight
		elif i % 20 == 1:
			u.health = 1        # badly hurt: stars


func _measure(label: String, node: Node, force: Callable) -> void:
	var full: int = 0
	var skip: int = 0
	for i in range(PASSES):
		force.call()
		var t0: int = Time.get_ticks_usec()
		node._process(0.0)
		full += Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		node._process(0.0)
		skip += Time.get_ticks_usec() - t0
	print("  %-16s full pass %.3f ms | skipped frame %.3f ms" % [label,
		float(full) / 1000.0 / PASSES, float(skip) / 1000.0 / PASSES])


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 1:
		_spawn()   # after the renderers' _ready (their MultiMeshes)
	if _frames < 3:
		return false
	print("render loops, %d units:" % UNITS)
	_measure("UnitRenderer", _ur, func() -> void: _ur._placed_physics_frame = -1)
	_measure("StatusFx", _fx, func() -> void: _fx._placed_physics_frame = -1)
	_measure("Stars", _stars, func() -> void: _stars._placed_physics_frame = -1)
	_measure("WaterFx", _water, func() -> void: _water._placed_physics_frame = -1)
	return true
