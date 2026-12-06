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
