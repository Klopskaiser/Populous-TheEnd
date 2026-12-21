extends SceneTree

## Cost of the fog of war (2026-12-20): one sight refresh per tribe with 1000 units each,
## on the large map (288), units gathered in their bases or spread over the whole disc.
## No test_ prefix: measures, does not judge.
##
##   godot --headless -s res://tests/benchmark_fog.gd

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const UNITS_PER_TRIBE: int = 1000
const ROUNDS: int = 20


func _initialize() -> void:
	for spread in [false, true]:
		_run(spread)
	quit(0)


func _run(spread: bool) -> void:
	var td: TerrainData = TerrainData.new(288)
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = []
	for i in range(4):
		tribes.append(Tribe.new(i))
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var bases: Array[Vector2] = [Vector2(80, 80), Vector2(208, 80), Vector2(80, 208),
		Vector2(208, 208)]
	for t in range(4):
		for i in range(UNITS_PER_TRIBE):
			var p: Vector2
			if spread:
				var a: float = rng.randf() * TAU
				p = Vector2(144, 144) + Vector2(cos(a), sin(a)) * sqrt(rng.randf()) * 125.0
			else:
				var a2: float = rng.randf() * TAU
				p = bases[t] + Vector2(cos(a2), sin(a2)) * sqrt(rng.randf()) * 30.0
			um.spawn_unit(BRAVE_SCENE, t, Vector3(p.x, 5.0, p.y))
	var fog: FogOfWar = FogOfWar.new()
	fog.setup(td.size, tribes, um, bm, true)
	var total: int = 0
	var worst: int = 0
	var stamped: int = 0
	for r in range(ROUNDS):
		for t in range(4):
			var t0: int = Time.get_ticks_usec()
			fog.refresh_tribe(t)
			var dt: int = Time.get_ticks_usec() - t0
			total += dt
			worst = maxi(worst, dt)
			stamped += fog.dbg_stamped
	var n: float = float(ROUNDS * 4)
	print("Nebel %s: %d Einheiten je Stamm, Auffrischung %.2f ms im Schnitt, schlimmste %.2f ms,"
		% ["verteilt" if spread else "in den Basen", UNITS_PER_TRIBE, float(total) / n / 1000.0,
		float(worst) / 1000.0] + " %.0f Stempel je Stamm; Spieler alle %.2f s, 3 KIs alle %.2f s: %.1f ms/s"
		% [float(stamped) / n, Balance.FOG_UPDATE_INTERVAL, Balance.FOG_UPDATE_INTERVAL_AI,
		float(total) / n / 1000.0 * (1.0 / Balance.FOG_UPDATE_INTERVAL
			+ 3.0 / Balance.FOG_UPDATE_INTERVAL_AI)])
	fog.free()
	bm.free()
	um.free()
	wpm.free()
	tm.free()
