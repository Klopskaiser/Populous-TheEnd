extends TestBase

## Phase 7i: manned huts + growth control. A hut only produces while it has crew
## (braves hidden inside, still counted in population, no mana cost); the rate
## scales with crew, an empty hut produces nothing. Nearby idle braves are
## auto-manned per the tribe's growth mode; the hard unit cap is enforced.
##
## Phase 10f: crew capacity is per upgrade stage (2 at stage 0), so the tests read
## `hut.crew_capacity()` instead of a class constant, and the rate is LINEAR in
## the crew (no full-crew bonus any more). The worlds built here hold neither
## trees nor wood piles, so no upgrade can start (_upgrade_wood_reachable) and the
## crew tests stay unaffected by it.

const TICK: float = 0.05
const SPAWN_SECONDS: float = Balance.HUT_SPAWN_SECONDS_PER_WORKER
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world() -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	return {"td": td, "nav": nav, "tribe": tribe, "um": um, "bm": bm, "tm": tm, "wpm": wpm}


func _free_world(w: Dictionary) -> void:
	w.tm.free()
	w.wpm.free()
	w.bm.free()
	w.um.free()


func _place_hut(w: Dictionary, cell: Vector2i) -> Hut:
	return w.bm.place(HUT_SCENE, w.tribe, cell, 0, true) as Hut


## One simulation step: move every unit, refresh the manager (hash/paths), then
## tick the hut (production / growth / crew admission on the fresh hash).
func _step(w: Dictionary, hut: Hut, dt: float) -> void:
	for u in w.um.units.duplicate():
		if is_instance_valid(u):
			u.tick(dt)
	w.um.tick(dt)
	hut.tick(dt)


func test_crew_admit_limit_and_eligibility() -> void:
	var w: Dictionary = _make_world()
	w.tribe.growth_mode = Tribe.GrowthMode.NONE   # no auto-manning interference
	var hut: Hut = _place_hut(w, Vector2i(60, 60))
	var cap: int = hut.crew_capacity()
	for i in range(cap):
		var b: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, hut.center_world())
		check(hut.admit_crew(b), "brave %d admitted as crew" % i)
	check(hut.crew_count() == cap, "hut is full at its stage crew capacity")
	var extra: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, hut.center_world())
	check(not hut.admit_crew(extra), "one brave past the capacity is refused")
	check(w.tribe.population() == cap + 1,
		"crew + the rejected brave all count toward population")
	_free_world(w)


func test_empty_hut_produces_nothing() -> void:
	var w: Dictionary = _make_world()
	w.tribe.growth_mode = Tribe.GrowthMode.NONE
	var hut: Hut = _place_hut(w, Vector2i(60, 60))
	for i in range(int(SPAWN_SECONDS / TICK) * 2):
		hut.tick(TICK)
	check(w.tribe.population() == 0, "an unmanned hut never spawns")
	check(hut.production_progress() < 0.0, "no production bar without crew")
	check_near(hut.growth_per_minute(), 0.0, "no growth without crew")
	_free_world(w)


## 10f: the rate is linear in the crew — n workers make n braves in the time one
## worker needs for one. No full-crew bonus any more.
func test_rate_scales_with_crew() -> void:
	var w: Dictionary = _make_world()
	var hut: Hut = _place_hut(w, Vector2i(60, 60))
	var cap: int = hut.crew_capacity()
	for i in range(cap):
		hut.admit_crew(w.um.spawn_unit(BRAVE_SCENE, 0, hut.center_world()))
	check_near(hut._spawn_rate_factor(), float(cap), "full crew = one unit of rate per worker")
	while hut.crew_count() > 1:
		hut.eject_crew(0)
	check(hut.crew_count() == 1, "one crew left after ejects")
	check_near(hut._spawn_rate_factor(), 1.0, "one worker produces at a rate of 1")
	check_near(hut.growth_per_minute(), 60.0 / SPAWN_SECONDS,
		"one worker's growth per minute is 60 / seconds-per-worker")
	_free_world(w)


func test_eject_returns_brave_to_world() -> void:
	var w: Dictionary = _make_world()
	w.tribe.growth_mode = Tribe.GrowthMode.NONE
	var hut: Hut = _place_hut(w, Vector2i(60, 60))
	var b: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, hut.center_world())
	hut.admit_crew(b)
	check(not (b in w.um.units), "crew brave is removed from the world (hidden)")
	var pop: int = w.tribe.population()
	hut.eject_crew(0)
	check(hut.crew_count() == 0, "crew empty after eject")
	check(b in w.um.units, "ejected brave is back in the world")
	check(w.tribe.population() == pop, "population unchanged by the eject")
	_free_world(w)


func test_growth_none_empties_huts() -> void:
	var w: Dictionary = _make_world()
	w.tribe.growth_mode = Tribe.GrowthMode.MAXIMUM
	var hut: Hut = _place_hut(w, Vector2i(60, 60))
	for i in range(hut.crew_capacity()):
		hut.admit_crew(w.um.spawn_unit(BRAVE_SCENE, 0, hut.center_world()))
	check(hut.crew_count() == hut.crew_capacity(), "manned before switching mode")
	w.tribe.growth_mode = Tribe.GrowthMode.NONE
	for i in range(int(Hut.GROWTH_INTERVAL / TICK) + 2):
		hut.tick(TICK)
	check(hut.crew_count() == 0, "NONE ejects all hut crew")
	_free_world(w)


func test_growth_maximum_auto_fills_from_nearby() -> void:
	var w: Dictionary = _make_world()
	w.tribe.growth_mode = Tribe.GrowthMode.MAXIMUM
	var hut: Hut = _place_hut(w, Vector2i(60, 60))
	# One idle brave per crew slot standing right next to the hut.
	for i in range(hut.crew_capacity()):
		w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(57 + i, 57)))
	var ok: bool = false
	for i in range(int(20.0 / TICK)):   # up to 20 s of sim
		_step(w, hut, TICK)
		if hut.crew_count() >= hut.crew_capacity():
			ok = true
			break
	check(ok, "MAXIMUM pulls nearby idle braves up to full crew")
	_free_world(w)


func test_growth_only_pulls_nearby_braves() -> void:
	var w: Dictionary = _make_world()
	w.tribe.growth_mode = Tribe.GrowthMode.MAXIMUM
	var hut: Hut = _place_hut(w, Vector2i(60, 60))
	# One idle brave far beyond MAN_RADIUS.
	var far: Unit = w.um.spawn_unit(BRAVE_SCENE, 0,
		w.nav.cell_to_world(Vector2i(60 + int(Hut.MAN_RADIUS) + 12, 60)))
	for i in range(int(6.0 / TICK)):
		_step(w, hut, TICK)
	check(hut.crew_count() == 0, "a distant idle brave is not pulled in")
	check(far.state != Unit.State.GARRISON, "the distant brave keeps standing idle")
	_free_world(w)


func test_manual_eject_holds() -> void:
	var w: Dictionary = _make_world()
	w.tribe.growth_mode = Tribe.GrowthMode.MAXIMUM
	var hut: Hut = _place_hut(w, Vector2i(60, 60))
	var cap: int = hut.crew_capacity()
	for i in range(cap):
		hut.admit_crew(w.um.spawn_unit(BRAVE_SCENE, 0, hut.center_world()))
	# Manual eject (crew tab): the ejected brave idles right at the hut, but the
	# override pins the crew below the MAXIMUM target — no auto-refill.
	hut.eject_crew(cap - 1, true)
	check(hut.manual_crew_override == cap - 1,
		"manual eject pins the crew at the reduced size")
	for i in range(int(4.0 / TICK)):
		_step(w, hut, TICK)
	check(hut.crew_count() == cap - 1,
		"MAXIMUM does not refill past a manual eject")
	_free_world(w)


func test_manual_man_holds() -> void:
	var w: Dictionary = _make_world()
	w.tribe.growth_mode = Tribe.GrowthMode.NONE
	var hut: Hut = _place_hut(w, Vector2i(60, 60))
	var b: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, hut.entrance_world())
	b.order_man_hut(hut, true)
	var housed: bool = false
	for i in range(int(20.0 / TICK)):
		_step(w, hut, TICK)
		if hut.crew_count() == 1:
			housed = true
			break
	check(housed, "the manually sent brave is admitted")
	check(hut.manual_crew_override == 1, "manual manning pins the crew size")
	for i in range(int(4.0 / TICK)):
		_step(w, hut, TICK)
	check(hut.crew_count() == 1, "NONE does not empty a manually manned hut")
	_free_world(w)


func test_slider_change_clears_overrides() -> void:
	var w: Dictionary = _make_world()
	w.tribe.growth_mode = Tribe.GrowthMode.MAXIMUM
	var hut: Hut = _place_hut(w, Vector2i(60, 60))
	for i in range(hut.crew_capacity()):
		hut.admit_crew(w.um.spawn_unit(BRAVE_SCENE, 0, hut.center_world()))
	hut.eject_crew(hut.crew_capacity() - 1, true)
	check(hut.manual_crew_override >= 0, "override set before the slider moves")
	w.tribe.set_growth_mode(Tribe.GrowthMode.MAXIMUM)
	check(hut.manual_crew_override == -1, "moving the slider clears the override")
	var ok: bool = false
	for i in range(int(10.0 / TICK)):
		_step(w, hut, TICK)
		if hut.crew_count() >= hut.crew_capacity():
			ok = true
			break
	check(ok, "after the slider move the hut follows MAXIMUM again")
	_free_world(w)


func test_paused_hut_produces_nothing() -> void:
	var w: Dictionary = _make_world()
	# MAXIMUM so the growth tick does not eject the crew (pause must not).
	w.tribe.growth_mode = Tribe.GrowthMode.MAXIMUM
	var hut: Hut = _place_hut(w, Vector2i(60, 60))
	var cap: int = hut.crew_capacity()
	for i in range(cap):
		hut.admit_crew(w.um.spawn_unit(BRAVE_SCENE, 0, hut.center_world()))
	hut.paused = true
	var pop: int = w.tribe.population()
	for i in range(int(SPAWN_SECONDS / TICK) * 2):
		hut.tick(TICK)
	check(w.tribe.population() == pop, "a paused hut never spawns")
	check(hut.production_progress() < 0.0, "no production bar while paused")
	check(hut.crew_count() == cap, "the crew stays housed while paused")
	_free_world(w)


func test_hard_unit_cap() -> void:
	var w: Dictionary = _make_world()
	var dummies: Array[Unit] = []
	while w.tribe.population() < Tribe.MAX_UNITS:
		var u: Unit = Unit.new()
		dummies.append(u)
		w.tribe.add_unit(u)
	check(w.tribe.at_unit_cap(), "tribe reports being at the cap")
	var over: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	check(over == null, "spawn_unit refuses beyond the hard cap")
	check(w.tribe.population() == Tribe.MAX_UNITS, "population held exactly at the cap")
	for u in dummies:
		u.free()
	_free_world(w)


## Bug 2026-12-10 (user report: many huts rallied onto a ritual chamber with a
## full line, only some seemed to produce): a brave refused by the full line used
## to stay idle at the hut door for good. It now walks to the rally and joins the
## line as soon as it has room.
func test_hut_brave_waits_for_a_full_rally_line() -> void:
	var w: Dictionary = _make_world()
	var hut: Hut = _place_hut(w, Vector2i(30, 30))
	var chamber: TrainingBuilding = w.bm.place(
		preload("res://scenes/buildings/ritual_chamber.tscn"), w.tribe,
		Vector2i(50, 30), 0, true) as TrainingBuilding
	chamber.queue_limit = 1
	var blocker: Brave = w.um.spawn_unit(BRAVE_SCENE, 0,
		chamber.entrance_world() + Vector3(0.0, 0.0, 3.0)) as Brave
	blocker.order_train(chamber)
	check(not chamber.has_queue_room(), "the line is full (test precondition)")
	hut.rally_point = chamber.center_world()
	hut._spawn_brave()
	var fresh: Brave = null
	for u in w.um.units:
		if u is Brave and u != blocker:
			fresh = u
	check(fresh != null and fresh.train_target == null, "the full line refuses the new brave")
	check(fresh != null and fresh.state == Unit.State.MOVE,
		"the refused brave walks to the rally instead of idling at the hut")
	check(hut._rally_waiters.size() == 1, "the hut keeps it as a waiting brave")
	# The line frees up: the next waiter check hands the brave over.
	chamber.remove_trainee(blocker)
	blocker.cancel_training()
	hut._tick_rally_waiters()
	check(fresh != null and fresh.train_target == chamber, "the waiting brave joins the line")
	check(hut._rally_waiters.is_empty(), "and leaves the waiting list")
	_free_world(w)
