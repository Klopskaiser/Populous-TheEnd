extends TestBase

## Hut rally point by right-click onto a building (user spec 2026-12-06): when the
## click hits a building, the rally point is that building's CENTRE — not the
## terrain hit, which for a click on the top / far half of the 2.5 m click box
## lies on the ground BEHIND the building, outside its footprint. Then the
## building blinked as "hit", but rally_training_building() found nothing and the
## braves stopped in front of the barracks / ritual chamber.
## Covers SelectionManager.rally_point_for() (the raycast itself needs a camera
## and physics space, which these headless tests do not have) and the hut's
## routing of fresh braves into the queue.

const TICK: float = 0.05

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const TRAINING_SCENES: Array[PackedScene] = [
	preload("res://scenes/buildings/warrior_camp.tscn"),
	preload("res://scenes/buildings/temple.tscn"),
	preload("res://scenes/buildings/training_hall.tscn"),
	preload("res://scenes/buildings/firewarrior_camp.tscn"),
	preload("res://scenes/buildings/ritual_chamber.tscn"),
]
const CHAMBER_SCENE: PackedScene = preload("res://scenes/buildings/ritual_chamber.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world() -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	var enemy: Tribe = Tribe.new(1)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe, enemy] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	return {"td": td, "nav": nav, "tribe": tribe,
		"unit_manager": um, "building_manager": bm, "tree_manager": tm,
		"wood_pile_manager": wpm, "commands": tc}


func _free_world(w: Dictionary) -> void:
	w.commands.free()
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


## Ground point one cell past the far (+z) edge of `b`'s footprint — where the
## terrain ray lands for a click on the top of the click box.
func _behind(w: Dictionary, b: Building) -> Vector3:
	return w.nav.cell_to_world(Vector2i(b.cell.x + b.footprint.x / 2, b.cell.y + b.footprint.y))


## Every training building incl. the ritual chamber: a click that hit the
## building gives its centre, and that resolves to the building — even though
## the terrain hit (behind it) would not.
func test_click_on_training_building_rallies_to_its_centre() -> void:
	for scene: PackedScene in TRAINING_SCENES:
		var w: Dictionary = _make_world()
		var hut: Hut = w.building_manager.place(
			HUT_SCENE, w.tribe, Vector2i(20, 30), 0, true) as Hut
		var camp: TrainingBuilding = w.building_manager.place(
			scene, w.tribe, Vector2i(34, 30), 0, true) as TrainingBuilding
		check(camp != null, "%s placed" % scene.resource_path)
		var behind: Vector3 = _behind(w, camp)
		# The old behaviour: the terrain hit behind the building misses it.
		hut.rally_point = behind
		check(hut.rally_training_building() == null,
			"%s: the terrain hit behind it lies outside the footprint (the bug)" % camp.display_name())
		var p: Vector3 = SelectionManager.rally_point_for(hut, behind, camp)
		check(p.is_equal_approx(camp.center_world()),
			"%s: a building hit puts the rally point at its centre" % camp.display_name())
		hut.rally_point = p
		check(hut.rally_training_building() == camp,
			"%s: the centre resolves to the building" % camp.display_name())
		_free_world(w)


## No building hit -> the terrain hit; a click on the selected building itself
## keeps the terrain hit too (its own footprint is solid).
func test_rally_falls_back_to_terrain() -> void:
	var w: Dictionary = _make_world()
	var hut: Hut = w.building_manager.place(
		HUT_SCENE, w.tribe, Vector2i(20, 30), 0, true) as Hut
	var ground: Vector3 = w.nav.cell_to_world(Vector2i(40, 40))
	check(SelectionManager.rally_point_for(hut, ground, null) == ground,
		"no building under the cursor: the terrain hit")
	check(SelectionManager.rally_point_for(hut, ground, hut) == ground,
		"the selected hut itself: the terrain hit, never its own centre")
	check(SelectionManager.rally_point_for(hut, Vector3.INF, null) == Vector3.INF,
		"void / sky: nothing to set")
	_free_world(w)


## End to end: rally set by the click helper onto the ritual chamber — the next
## brave the manned hut brings forth queues for the chamber instead of stopping
## in front of it.
func test_hut_brave_enters_clicked_ritual_chamber() -> void:
	var w: Dictionary = _make_world()
	var hut: Hut = w.building_manager.place(
		HUT_SCENE, w.tribe, Vector2i(20, 30), 0, true) as Hut
	var chamber: RitualChamber = w.building_manager.place(
		CHAMBER_SCENE, w.tribe, Vector2i(34, 30), 0, true) as RitualChamber
	hut.rally_point = SelectionManager.rally_point_for(hut, _behind(w, chamber), chamber)
	for i in range(hut.crew_capacity()):
		hut.admit_crew(w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
			w.nav.cell_to_world(Vector2i(18, 28))))
	var base: int = w.tribe.population()
	for i in range(int(Balance.HUT_SPAWN_SECONDS_PER_WORKER / TICK) * 2 + 5):
		hut.tick(TICK)
		if w.tribe.population() > base:
			break
	check(w.tribe.population() == base + 1, "the manned hut spawned a brave")
	var brave: Brave = null
	for u: Unit in w.tribe.units:
		if u is Brave and u.state != Unit.State.GARRISON:   # skip hidden crew
			brave = u as Brave
	check(brave != null and brave.state == Unit.State.TRAIN,
		"the new brave heads into the ritual chamber")
	check(brave != null and brave.train_target == chamber and brave in chamber.incoming,
		"the brave is queued at the ritual chamber")
	_free_world(w)


# --- Double click on a building (user spec 2026-12-11) -------------------------------

## Same type = same script: huts of every upgrade stage match, other buildings
## (incl. a subclass such as the fire-ram workshop next to the workshop) do not;
## construction sites, destroyed and foreign buildings stay out.
func test_double_click_building_type_filter() -> void:
	var w: Dictionary = _make_world()
	var bm: BuildingManager = w.building_manager
	var enemy: Tribe = Tribe.new(1)
	var hut_a: Hut = bm.place(HUT_SCENE, w.tribe, Vector2i(20, 30), 0, true) as Hut
	var hut_b: Hut = bm.place(HUT_SCENE, w.tribe, Vector2i(30, 30), 0, true) as Hut
	hut_b.upgrade_stage = 1
	var hut_site: Hut = bm.place(HUT_SCENE, w.tribe, Vector2i(40, 30), 0, false) as Hut
	var hut_dead: Hut = bm.place(HUT_SCENE, w.tribe, Vector2i(50, 30), 0, true) as Hut
	hut_dead.health = 0
	var hut_enemy: Hut = bm.place(HUT_SCENE, enemy, Vector2i(60, 30), 0, true) as Hut
	var workshop: Building = bm.place(
		preload("res://scenes/buildings/workshop.tscn"), w.tribe, Vector2i(20, 45), 0, true)
	var ram_shop: Building = bm.place(
		preload("res://scenes/buildings/fire_ram_workshop.tscn"), w.tribe, Vector2i(34, 45), 0, true)
	var all: Array[Building] = [hut_a, hut_b, hut_site, hut_dead, hut_enemy, workshop, ram_shop]

	var picked: Array[Building] = SelectionManager.filter_buildings_of_type(all, hut_a)
	check(picked.size() == 2 and hut_a in picked and hut_b in picked,
		"a finished hut picks the finished own huts of every stage (got %d)" % picked.size())
	picked = SelectionManager.filter_buildings_of_type(all, hut_site)
	check(picked.size() == 1 and picked[0] == hut_site,
		"a hut site picks only the hut sites")
	picked = SelectionManager.filter_buildings_of_type(all, workshop)
	check(picked.size() == 1 and picked[0] == workshop,
		"the workshop does not pick the fire-ram workshop (subclass)")

	# The right-click then gives every picked building the same rally point.
	var ground: Vector3 = w.nav.cell_to_world(Vector2i(45, 60))
	for b in SelectionManager.filter_buildings_of_type(all, hut_a):
		b.rally_point = SelectionManager.rally_point_for(b, ground, null)
	check(hut_a.rally_point == ground and hut_b.rally_point == ground,
		"both selected huts share the clicked rally point")
	check(hut_site.rally_point != ground, "the unselected site keeps its own")
	_free_world(w)


## The on-screen check projects the click box: eight corners spanning the
## footprint from the ground up.
func test_building_pick_world_points_span_the_click_box() -> void:
	var w: Dictionary = _make_world()
	var hut: Hut = w.building_manager.place(
		HUT_SCENE, w.tribe, Vector2i(20, 30), 0, true) as Hut
	var pts: PackedVector3Array = hut.pick_world_points()
	check(pts.size() == 8, "eight corners")
	var box: AABB = AABB(pts[0], Vector3.ZERO)
	for p in pts:
		box = box.expand(p)
	check(is_equal_approx(box.size.x, float(hut.footprint.x) * TerrainData.CELL_SIZE)
		and is_equal_approx(box.size.z, float(hut.footprint.y) * TerrainData.CELL_SIZE),
		"the box covers the footprint")
	check(box.size.y > 1.0 and is_equal_approx(box.position.y, hut.center_world().y),
		"it stands on the ground and has the click box height")
	var c: Vector3 = hut.center_world()
	check(box.has_point(c + Vector3(0.0, 0.5, 0.0)), "the building centre lies inside")
	_free_world(w)
