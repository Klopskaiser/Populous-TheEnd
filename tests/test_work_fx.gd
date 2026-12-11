extends TestBase

## Work effects of buildings (user spec 2026-12-11, BuildingWorkFx): which models
## ship effect points, that the node is built from them, and WHEN a building counts
## as working (Building.is_working()): a hut bringing forth braves, a camp with a
## trainee inside, a forester growing a tree, a workshop building a vehicle. The look
## itself is checked with tests/diag_village_models.gd -- <dir> arbeit (needs a
## renderer).

const TICK: float = 0.1
const MAX_TICKS: int = 3000

const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const WARRIOR_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/warrior_camp.tscn")
const FORESTER_SCENE: PackedScene = preload("res://scenes/buildings/forester.tscn")
const WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/workshop.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")


func _make_world() -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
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
	um.building_manager = bm
	return {"tribe": tribe, "unit_manager": um, "building_manager": bm,
		"tree_manager": tm, "wood_pile_manager": wpm}


func _free_world(w: Dictionary) -> void:
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


func _tick_world(w: Dictionary) -> void:
	w.building_manager.tick(TICK)
	for u in w.unit_manager.units.duplicate():
		if is_instance_valid(u):
			u.tick(TICK)
	w.unit_manager.tick(TICK)


# --- Effect files and the node built from them ----------------------------------------

func test_which_kinds_ship_effects() -> void:
	for kind in [&"hut", &"hut1", &"hut2", &"hut3", &"hut4", &"warrior_camp",
			&"firewarrior_camp", &"temple", &"forester", &"training_hall", &"workshop",
			&"airship_wharf", &"fireram_workshop", &"ritual_chamber"]:
		check(BuildingWorkFx.has_effects(kind), "%s ships work effects" % kind)
	# User spec: watchtower, wood depot and reincarnation site need none.
	for kind in [&"watchtower", &"wood_depot", &"reincarnation_site", &""]:
		check(not BuildingWorkFx.has_effects(kind), "%s has no work effects" % kind)


func test_node_is_built_from_the_file() -> void:
	var emitters: Array = BuildingWorkFx._data(&"workshop")
	var kinds: Dictionary = {}
	var quads: int = 0
	for e in emitters:
		kinds[e["art"]] = true
		quads += int(BuildingWorkFx.KINDS[e["art"]]["count"])
	check(kinds.has("rauch") and kinds.has("funken") and kinds.has("staub"),
		"the workshop smokes, sparks and raises dust")
	var fx: BuildingWorkFx = BuildingWorkFx.create(&"workshop", 7)
	check(fx != null, "the effects node is built")
	if fx == null:
		return
	check(fx.get_child_count() == kinds.size(), "one MultiMesh per effect kind")
	var built: int = 0
	for child in fx.get_children():
		var inst: MultiMeshInstance3D = child as MultiMeshInstance3D
		check(inst != null and not inst.visible, "an effect group starts hidden")
		if inst != null:
			built += inst.multimesh.instance_count
	check(built == quads, "every emitter got its quads (%d of %d)" % [built, quads])
	check(not fx.is_running(), "nothing runs before the building works")
	check(BuildingWorkFx.create(&"watchtower", 7) == null, "no file, no node")
	fx.free()


# --- When a building works ---------------------------------------------------------------

func test_hut_works_while_bringing_forth_braves() -> void:
	var w: Dictionary = _make_world()
	var hut: Hut = w.building_manager.place(HUT_SCENE, w.tribe, Vector2i(40, 40), 0, true) as Hut
	check(not hut.is_working(), "an empty hut does not work")
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, hut.entrance_world())
	check(hut.admit_crew(brave), "the brave moves in")
	check(hut.is_working(), "a manned hut works")
	hut.paused = true
	check(not hut.is_working(), "not while paused")
	hut.paused = false
	hut.health = int(float(hut.max_health) * 0.5)
	check(not hut.is_usable(), "a damaged hut is out of use (the tick switches the effects off)")
	_free_world(w)


func test_camp_works_while_training() -> void:
	var w: Dictionary = _make_world()
	var camp: TrainingBuilding = w.building_manager.place(
		WARRIOR_CAMP_SCENE, w.tribe, Vector2i(40, 40), 0, true) as TrainingBuilding
	check(not camp.is_working(), "an empty camp does not work")
	var brave: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, camp.entrance_world()) as Brave
	brave.order_train(camp)
	check(not camp.is_working(), "a brave on its way to the line is not work")
	var ticks: int = 0
	while camp.trainee == null and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(camp.trainee != null, "the brave went in")
	check(camp.is_working(), "a camp with a trainee inside works")
	camp.paused = true
	check(not camp.is_working(), "not while paused")
	camp.paused = false
	while camp.trainee != null and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(not camp.is_working(), "done training: the work stops")
	_free_world(w)


func test_forester_works_while_growing_a_tree() -> void:
	var w: Dictionary = _make_world()
	var f: Forester = w.building_manager.place(
		FORESTER_SCENE, w.tribe, Vector2i(40, 40), 0, true) as Forester
	check(not f.is_working(), "an unstaffed forester does not work")
	f._active_workers = 1
	f._plant_progress = 0.0
	check(f.is_working(), "staffed and growing: works")
	# Area full: the seedling is ready but nobody can plant it.
	f._plant_progress = Forester.PLANT_WORK_PER_TREE
	check(not f.is_working(), "a finished seedling that cannot be planted is not work")
	f.paused = true
	f._plant_progress = 0.0
	check(not f.is_working(), "not while paused")
	_free_world(w)


func test_workshop_works_while_building_a_vehicle() -> void:
	var w: Dictionary = _make_world()
	var ws: Workshop = w.building_manager.place(
		WORKSHOP_SCENE, w.tribe, Vector2i(40, 40), 0, true) as Workshop
	check(not ws.is_working(), "an empty workshop does not work")
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, ws.entrance_world() + Vector3(1.0, 0.0, 1.0)) as Brave
	brave.order_workshop(ws)
	w.wood_pile_manager.deposit(ws.delivery_point(), 10)
	var ticks: int = 0
	while not ws.production_active and ticks < MAX_TICKS:
		check(not ws.is_working(), "manned but not building yet: no work")
		_tick_world(w)
		ticks += 1
	check(ws.production_active, "the production started")
	check(ws.is_working(), "building a vehicle with a worker inside: works")
	# The worker leaves: the production is lost, the work stops.
	ws.eject_worker(0)
	_tick_world(w)
	check(not ws.is_working(), "nobody inside: no work")
	_free_world(w)
