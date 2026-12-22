extends TestBase

## Bauzeit (Nutzervorgabe 2026-12-15): BUILD_WORK_PER_WOOD Arbeitersekunden je Holz, die sich
## die Arbeiter teilen (Building.add_build_work), dann BUILD_FINISH_TIME Sekunden Abschluss am
## Ende, den mehr Arbeiter nicht verkürzen (Building._tick_build_finish). Hausausbauten nur
## den Holzanteil (Hut.upgrade_work_seconds), ohne Abschluss.
##
## The workers are simulated by calling add_build_work directly (one call = one worker for
## one tick), in the game's order: workers first, then the site's own tick.

const TICK: float = 0.1
## One tick is lost at the end of the wood share (the last worker call is capped) and the
## finish runs one site tick late — both well inside this.
const TOLERANCE: float = 0.35

const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world() -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe] as Array[Tribe], null, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	return {"td": td, "nav": nav, "tribe": tribe, "um": um, "bm": bm, "wpm": wpm}


func _free_world(w: Dictionary) -> void:
	w.bm.free()
	w.um.free()
	w.wpm.free()


## A hut site with a level plot and `wood` delivered (all of it when -1).
func _site(w: Dictionary, wood: int = -1) -> Building:
	var site: Building = w.bm.place(HUT_SCENE, w.tribe, Vector2i(40, 40), 0, false)
	for c in site._flatten_remaining.keys():
		site.work_flatten(c, 100.0)
	var amount: int = site.wood_cost if wood < 0 else wood
	w.wpm.deposit(site.delivery_point(), amount)
	for i in range(40):
		site.tick(0.5)
		if site.wood_delivered >= amount:
			break
	return site


## Seconds until the site is finished with `workers` building every tick (-1 = not within
## `limit` seconds).
func _build(site: Building, workers: int, limit: float = 60.0) -> float:
	for i in range(int(limit / TICK)):
		for k in range(workers):
			site.add_build_work(TICK)
		site.tick(TICK)
		if not site.under_construction:
			return (i + 1) * TICK
	return -1.0


func _expected(site: Building, workers: int) -> float:
	return Balance.BUILD_WORK_PER_WOOD * site.wood_cost / workers + Balance.BUILD_FINISH_TIME


func test_site_is_ready_to_build() -> void:
	var w: Dictionary = _make_world()
	var site: Building = _site(w)
	check(site.foundation_done, "the plot is level")
	check(site.wood_delivered >= site.wood_cost, "all wood is on site (%d/%d)"
		% [site.wood_delivered, site.wood_cost])
	check(is_equal_approx(site.build_work_seconds(), Balance.BUILD_WORK_PER_WOOD * site.wood_cost),
		"the wood share is BUILD_WORK_PER_WOOD x wood_cost worker-seconds")
	_free_world(w)


func test_one_worker_needs_wood_share_plus_finish() -> void:
	var w: Dictionary = _make_world()
	var site: Building = _site(w)
	var t: float = _build(site, 1)
	var want: float = _expected(site, 1)
	check(absf(t - want) <= TOLERANCE,
		"one worker: %.1f s (2 s x %d wood + 4 s finish = %.1f s)" % [t, site.wood_cost, want])
	_free_world(w)


func test_more_workers_shorten_only_the_wood_share() -> void:
	var w: Dictionary = _make_world()
	var site: Building = _site(w)
	var t: float = _build(site, 4)
	var want: float = _expected(site, 4)
	check(absf(t - want) <= TOLERANCE,
		"four workers: %.1f s (wood share / 4 + finish = %.1f s)" % [t, want])
	_free_world(w)


func test_the_finish_is_not_shortened_by_a_crowd() -> void:
	var w: Dictionary = _make_world()
	var site: Building = _site(w)
	var t: float = _build(site, 20)
	check(t >= Balance.BUILD_FINISH_TIME,
		"twenty workers still need the full finish (%.1f s >= %.1f s)" % [t, Balance.BUILD_FINISH_TIME])
	check(absf(t - _expected(site, 20)) <= TOLERANCE,
		"twenty workers: %.1f s (expected %.1f s)" % [t, _expected(site, 20)])
	_free_world(w)


func test_the_finish_pauses_without_workers() -> void:
	var w: Dictionary = _make_world()
	var site: Building = _site(w)
	# Build the wood share (one worker), then let the site tick on its own.
	for i in range(int((site.build_work_seconds() + 1.0) / TICK)):
		site.add_build_work(TICK)
		site.tick(TICK)
	check(site.in_build_finish(), "the wood share is done, the finish is due")
	var p: float = site.build_progress
	for i in range(int(10.0 / TICK)):
		site.tick(TICK)
	check(site.under_construction, "without a worker the finish does not run by itself")
	check(is_equal_approx(site.build_progress, p), "and the bar does not move")
	_free_world(w)


func test_missing_wood_caps_the_wood_share() -> void:
	var w: Dictionary = _make_world()
	var site: Building = _site(w, 2)
	check(site.wood_delivered == 2 and site.wood_cost > 2, "only part of the wood is on site")
	_build(site, 4, 30.0)
	var cap: float = 2.0 / float(site.wood_cost) * site.build_wood_share()
	check(site.under_construction, "the site cannot finish without its wood")
	check(not site.in_build_finish(), "and the finish does not start")
	check(absf(site.build_progress - cap) < 0.001,
		"the bar stops at the delivered wood's part of the wood share (%.3f, cap %.3f)"
			% [site.build_progress, cap])
	_free_world(w)


func test_hut_upgrade_takes_only_its_wood_share() -> void:
	var w: Dictionary = _make_world()
	var hut: Hut = w.bm.place(HUT_SCENE, w.tribe, Vector2i(40, 40), 0, true) as Hut
	var secs: float = hut.upgrade_work_seconds()
	check(is_equal_approx(secs, Balance.BUILD_WORK_PER_WOOD * Balance.HUT_UPGRADE_WOOD_COST),
		"an upgrade is HUT_UPGRADE_WOOD_COST x BUILD_WORK_PER_WOOD worker-seconds (%.1f), no finish"
			% secs)
	hut.begin_upgrade()
	hut.upgrade_wood = Balance.HUT_UPGRADE_WOOD_COST
	var t: float = -1.0
	for i in range(int(30.0 / TICK)):
		hut.work_upgrade(Balance.HUT_UPGRADE_RATE_FACTOR * TICK / secs)   # one worker
		if hut.upgrade_stage == 1:
			t = (i + 1) * TICK
			break
	check(absf(t - secs / Balance.HUT_UPGRADE_RATE_FACTOR) <= TOLERANCE,
		"one worker finishes the upgrade in %.1f s (expected %.1f s)"
			% [t, secs / Balance.HUT_UPGRADE_RATE_FACTOR])
	check(not hut.upgrading, "and the upgrade flag is cleared")
	_free_world(w)


## User spec 2026-12-21: the fairy queen's tribe builds without the finish — a new site is
## done with its last wood share; other tribes keep BUILD_FINISH_TIME.
func test_fairy_queen_builds_without_the_finish() -> void:
	var w: Dictionary = _make_world()
	w.tribe.shaman_kind = ShamanKind.FAIRY_QUEEN
	var site: Building = _site(w)
	check(is_zero_approx(site.build_finish_time()), "no finish for her tribe")
	check(is_equal_approx(site.build_wood_share(), 1.0), "the whole bar is the wood share")
	var t: float = _build(site, 1)
	var want: float = Balance.BUILD_WORK_PER_WOOD * site.wood_cost
	check(t > 0.0 and absf(t - want) <= TOLERANCE,
		"one worker: %.1f s (only the wood share, %.1f s)" % [t, want])
	check(not site.under_construction, "the site is finished")
	_free_world(w)
	var w2: Dictionary = _make_world()
	w2.tribe.shaman_kind = ShamanKind.LAMIA
	check(is_equal_approx(_site(w2).build_finish_time(), Balance.BUILD_FINISH_TIME),
		"another tribe keeps the finish")
	_free_world(w2)


## User spec 2026-12-22: her hut upgrade costs two wood less (2 instead of 4, 4 worker-seconds).
func test_fairy_queen_hut_upgrade_costs_two_wood_less() -> void:
	var w: Dictionary = _make_world()
	w.tribe.shaman_kind = ShamanKind.FAIRY_QUEEN
	var hut: Hut = w.bm.place(HUT_SCENE, w.tribe, Vector2i(40, 40), 0, true) as Hut
	var cost: int = Balance.HUT_UPGRADE_WOOD_COST - Balance.FAIRY_HUT_UPGRADE_DISCOUNT
	check(cost == 2, "half the wood of the others")
	check(hut.upgrade_wood_cost() == cost, "%d wood (got %d)" % [cost, hut.upgrade_wood_cost()])
	check(is_equal_approx(hut.upgrade_work_seconds(), Balance.BUILD_WORK_PER_WOOD * cost),
		"%.1f worker-seconds" % hut.upgrade_work_seconds())
	hut.begin_upgrade()
	hut.upgrade_wood = cost
	var secs: float = hut.upgrade_work_seconds()
	for i in range(int(30.0 / TICK)):
		hut.work_upgrade(Balance.HUT_UPGRADE_RATE_FACTOR * TICK / secs)
		if hut.upgrade_stage == 1:
			break
	check(hut.upgrade_stage == 1, "her wood is enough to finish the upgrade")
	_free_world(w)
