extends SceneTree

## Kosten der Tiere (plans/10p Stufe 6), NICHT Teil der Suite: 80 Tiere mitten unter 400
## Einheiten (200 Krieger gegen 200 Krieger), dazu ein Feuersturm und ein Lavafluss, 20 s
## Spielzeit. Einmal ohne, einmal mit Tieren; gemessen werden AnimalManager.tick und der
## ganze Schritt (darin die Flaechenabfragen von Nahkampf, Feuer und Lava).
##
##   godot --headless --path . -s res://tests/benchmark_animals.gd

const TICK: float = 1.0 / 30.0
const TICKS: int = 600
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")


func _initialize() -> void:
	for round_i in range(2):   # the first round warms up
		for with_animals in [false, true]:
			_run(with_animals, round_i > 0)
	quit(0)


func _run(with_animals: bool, report: bool) -> void:
	seed(4242)
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1)]
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var c: Vector3 = nav.cell_to_world(Vector2i(64, 64))
	for i in range(200):
		for t in range(2):
			var u: Unit = um.spawn_unit(WARRIOR_SCENE, t, c + Vector3(
				(-14.0 if t == 0 else 6.0) + float(i % 10) * 0.9, 0.0, float(i / 10) * 0.9 - 9.0))
			u.order_move(c + Vector3(12.0 if t == 0 else -12.0, 0.0, 0.0), false, true)
	# Loaded at runtime: AnimalManager uses the autoloads, which this script precedes.
	var am: Node = null
	if with_animals:
		am = (load("res://scripts/core/animal_manager.gd") as GDScript).new()
		am.setup(td, nav, um, bm, tm, 4242)
		am.spawn_herds_in_area(c, Vector2(16.0, 16.0), 80)
	var storm: Node3D = FirestormSpell.FirestormShower.new()
	storm.setup(0, c, null, um, td)
	var lava: LavaFlow = LavaFlow.new()
	lava.setup(c + Vector3(0, 0, -12), Vector3(0, 0, 1), um, td)
	um.register_projectile(storm)
	um.register_projectile(lava)
	var alive_ticks: int = 0
	var animal_us: int = 0
	var total: int = 0
	var worst: int = 0
	for f in range(TICKS):
		var t0: int = Time.get_ticks_usec()
		if am != null:
			am.tick(TICK)
			animal_us += Time.get_ticks_usec() - t0
			alive_ticks += am.alive_count()
		um.tick_units(TICK)
		um.tick(TICK)
		var dt: int = Time.get_ticks_usec() - t0
		total += dt
		worst = maxi(worst, dt)
	if report:
		print("%s Schritt %.2f ms im Mittel, schlimmster %.1f ms%s" % [
			"mit 80 Tieren: " if with_animals else "ohne Tiere:    ", total / 1000.0 / TICKS, worst / 1000.0,
			"" if am == null else "; davon AnimalManager.tick %.3f ms; im Mittel lebten %d Tiere" % [
				animal_us / 1000.0 / TICKS, alive_ticks / TICKS]])
	if am != null:
		am.free()
	bm.free()
	um.free()
	wpm.free()
	tm.free()
