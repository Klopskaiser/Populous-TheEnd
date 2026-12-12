extends SceneTree

## Cost of the cursor badge (SelectionManager.cursor_badge, GameCursor polls it every
## 0.1 s while something is selected). It screen-picks the enemy under the cursor, so its
## cost grows with the number of enemies on the map. The headless match benchmarks do not
## run it (it is UI), hence this harness: a fixed field of enemy warriors, a real camera,
## one own unit selected, the badge asked at a grid of screen points.
##
## NOT part of the test suite. Run with:
##   godot --headless -s res://tests/benchmark_cursor_badge.gd

const BENCH_SEED: int = 20261212
const ENEMIES: int = 3000
const FIELD_HALF: float = 60.0
const ROUNDS: int = 20
const GRID: int = 6

const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")

## Loaded at runtime: SelectionManager reaches the GameState autoload, which a -s script
## cannot resolve at compile time (run_tests.gd loads its tests the same way).
var _sel: Node
var _um: UnitManager
var _camera: Camera3D
var _frames: int = 0


func _initialize() -> void:
	seed(BENCH_SEED)
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1)]
	_um = UnitManager.new()
	_um.setup(td, nav, tribes)
	root.add_child(_um)
	var commands: TribeCommands = TribeCommands.new()
	commands.setup(nav, null, _um)
	root.add_child(commands)
	var c: float = float(td.size) * 0.5
	var center: Vector3 = Vector3(c, 5.0, c)
	var own: Unit = _um.spawn_unit(WARRIOR_SCENE, 0, center + Vector3(0, 0, 30))
	for i in range(ENEMIES):
		var p: Vector3 = center + Vector3(randf_range(-FIELD_HALF, FIELD_HALF), 0,
			randf_range(-FIELD_HALF, FIELD_HALF))
		_um.spawn_unit(WARRIOR_SCENE, 1, p)
	for i in range(10):
		_um.spawn_unit(SIEGE_SCENE, 1, center + Vector3(-40 + i * 8, 0, -20))
	_camera = Camera3D.new()
	root.add_child(_camera)
	_camera.look_at_from_position(center + Vector3(0, 32, 30), center)
	_camera.current = true
	_sel = load("res://scripts/ui/selection_manager.gd").new()
	_sel.player_tribe_id = 0
	root.add_child(_sel)
	_sel.setup(_um, commands)
	_sel.select_units([own] as Array[Unit])


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false   # let the camera and the units settle into the tree
	var size: Vector2 = root.get_visible_rect().size
	var points: Array[Vector2] = []
	for gy in range(GRID):
		for gx in range(GRID):
			points.append(Vector2((gx + 0.5) * size.x / GRID, (gy + 0.5) * size.y / GRID))
	# Exactness: the prefilter must never change which unit is picked.
	var mismatches: int = 0
	var cam: Camera3D = root.get_camera_3d()
	for p in points:
		for dy in [-40.0, -12.0, 0.0, 12.0, 40.0]:
			var q: Vector2 = p + Vector2(dy * 0.7, dy)
			_sel.pick_prefilter = true
			var a: Unit = _sel._pick_unit_at(q, cam, -1)
			_sel.pick_prefilter = false
			var b: Unit = _sel._pick_unit_at(q, cam, -1)
			if a != b:
				mismatches += 1
	print("cursor badge: prefilter picks differently at %d of %d points"
		% [mismatches, points.size() * 5])
	# Stricter: no unit the prefilter rejects may have the point inside its full pick rect.
	_sel.pick_prefilter = true
	var t: Transform3D = cam.global_transform
	var focal: float = _sel._pick_focal_px(cam)
	var center: Vector2 = cam.unproject_position(t.origin - t.basis.z * 10.0)
	var violations: int = 0
	var rejected: int = 0
	var checked: int = 0
	for p in points:
		var axis: Vector2 = (p - center) / focal
		for u in _um.units:
			if u is CrewedVehicle:
				continue
			checked += 1
			if not _sel._sprite_surely_missed(u, t, axis, cam.near, focal):
				continue
			rejected += 1
			var rect: Rect2 = _sel._unit_screen_rect(u, cam)
			if rect.size.y > 0.0 and rect.grow(_sel.PICK_MARGIN_PX).has_point(p):
				violations += 1
	print("cursor badge: %d of %d unit checks rejected early, %d wrongly" % [rejected, checked, violations])
	for on in [false, true]:
		_sel.pick_prefilter = on
		var badges: Dictionary = {}
		var t0: int = Time.get_ticks_usec()
		for r in range(ROUNDS):
			for p in points:
				var b: int = _sel.cursor_badge(p)
				badges[b] = int(badges.get(b, 0)) + 1
		var calls: int = ROUNDS * points.size()
		var avg_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0 / calls
		print("cursor badge [prefilter %s]: %d enemies, %d calls, avg %.3f ms per call (polled 10x/s -> %.1f ms/s)"
			% ["on" if on else "off", ENEMIES, calls, avg_ms, avg_ms * 10.0])
		print("  badges seen: %s" % str(badges))
	return true
