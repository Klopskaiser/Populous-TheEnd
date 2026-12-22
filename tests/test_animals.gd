extends TestBase

## Neutral animals (user spec 2026-12-21, AnimalManager): they flee from units of every
## tribe and calm down again, warn their herd, keep to walkable cells, avoid buildings,
## prefer trees, are nobody's target, have hit points, spawn deterministically with their
## own generator, and their sheets load in the renderer.

const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const DT: float = 1.0 / 30.0


func _flat(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _world(td: TerrainData = null) -> Dictionary:
	if td == null:
		td = _flat()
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
	var am: AnimalManager = AnimalManager.new()
	am.setup(td, nav, um, bm, tm, 4242)
	return {"td": td, "nav": nav, "tribes": tribes, "tm": tm, "wpm": wpm, "um": um, "bm": bm, "am": am}


func _free(w: Dictionary) -> void:
	w.am.free()
	w.bm.free()
	w.um.free()
	w.wpm.free()
	w.tm.free()


func _run(w: Dictionary, seconds: float) -> void:
	for i in range(int(seconds / DT)):
		w.am.tick(DT)


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- Flight ----------------------------------------------------------------------------

func test_flees_from_a_unit_and_calms_down() -> void:
	var w: Dictionary = _world()
	var a: Animal = w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(60, 60)))
	var brave: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(55, 60)))
	_run(w, 0.4)
	check(a.state == Animal.State.FLEE and a.is_moving(), "a brave 5 m away makes the hind flee")
	check(a.speed == Balance.ANIMAL_FLEE_SPEED_DEER, "it runs at its flight speed")
	check(a.target.x > a.position.x - 0.01, "away from the brave (east)")
	_run(w, 3.0)
	check(_flat_dist(a.position, brave.position) > a.flee_radius(), "it ran out of the flight radius")
	_run(w, Balance.ANIMAL_CALM_TIME + 1.0)
	check(a.state == Animal.State.GRAZE, "without a unit near it calms down and grazes")
	check(_flat_dist(a.home, a.position) < 0.01, "and settles where it stopped")
	_free(w)


func test_units_of_every_tribe_scare_and_the_dead_do_not() -> void:
	for tribe_id in [0, 1]:
		var w: Dictionary = _world()
		var a: Animal = w.am.add_animal(Animal.Kind.MONKEY, w.nav.cell_to_world(Vector2i(60, 60)))
		w.um.spawn_unit(BRAVE_SCENE, tribe_id, w.nav.cell_to_world(Vector2i(60, 55)))
		_run(w, 0.4)
		check(a.state == Animal.State.FLEE, "a unit of tribe %d scares the monkey" % tribe_id)
		_free(w)
	var w2: Dictionary = _world()
	var b: Animal = w2.am.add_animal(Animal.Kind.DEER, w2.nav.cell_to_world(Vector2i(60, 60)))
	var dead: Unit = w2.um.spawn_unit(BRAVE_SCENE, 1, w2.nav.cell_to_world(Vector2i(57, 60)))
	dead.state = Unit.State.DEAD
	_run(w2, 0.5)
	check(b.state != Animal.State.FLEE, "a corpse scares nobody")
	_free(w2)


func test_units_outside_the_radius_are_ignored() -> void:
	var w: Dictionary = _world()
	var a: Animal = w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(60, 60)))
	w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(
		Vector2i(60 + int(Balance.ANIMAL_FLEE_RADIUS_DEER) + 2, 60)))
	_run(w, 0.5)
	check(a.state != Animal.State.FLEE, "a unit beyond the flight radius leaves it grazing")
	_free(w)


func test_the_herd_flees_along() -> void:
	var w: Dictionary = _world()
	var a: Animal = w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(60, 60)))
	var b: Animal = w.am.add_animal(Animal.Kind.STAG, w.nav.cell_to_world(Vector2i(70, 60)), a.herd)
	w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(56, 60)))
	check(_flat_dist(b.position, w.nav.cell_to_world(Vector2i(56, 60))) > b.flee_radius(),
		"setup: the stag itself is out of the unit's reach")
	_run(w, 0.4)
	check(a.state == Animal.State.FLEE and b.state == Animal.State.FLEE,
		"the hind's flight takes the stag of its herd along")
	_free(w)


func test_cornered_animals_never_leave_walkable_ground() -> void:
	# Water to the east (x >= 66): the brave in the west drives the animal toward it.
	var td: TerrainData = _flat()
	for z in range(td.verts):
		for x in range(66, td.verts):
			td.heights[z * td.verts + x] = 0.0
	var w: Dictionary = _world(td)
	var a: Animal = w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(62, 60)))
	w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(57, 60)))
	var always: bool = true
	var farthest: float = 0.0
	for i in range(300):
		w.am.tick(DT)
		always = always and w.nav.is_cell_walkable(w.nav.world_to_cell(a.position))
		farthest = maxf(farthest, _flat_dist(a.position, w.nav.cell_to_world(Vector2i(57, 60))))
	check(always, "fleeing toward water it stays on walkable cells")
	check(farthest > Balance.ANIMAL_FLEE_RADIUS_DEER,
		"it turns along the shore and gets away instead of standing still (%.1f m)" % farthest)
	_free(w)


func test_wandering_stays_on_walkable_cells_between_thickets() -> void:
	var w: Dictionary = _world()
	# Thorn thickets block 3 x 3 cells each (fill_solid_region), trees their own cells.
	for c in [Vector2i(56, 56), Vector2i(64, 58), Vector2i(58, 66), Vector2i(66, 66)]:
		w.nav.fill_solid_region(Rect2i(c - Vector2i(1, 1), Vector2i(3, 3)), true)
	for c in [Vector2i(60, 54), Vector2i(54, 62), Vector2i(62, 62), Vector2i(68, 60)]:
		w.tm.spawn_tree(c, 3)
	var a: Animal = w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(60, 60)))
	var m: Animal = w.am.add_animal(Animal.Kind.MONKEY, w.nav.cell_to_world(Vector2i(61, 61)))
	var always: bool = true
	var moved: bool = false
	var start: Vector3 = a.position
	for i in range(int(120.0 / DT)):
		w.am.tick(DT)
		for x in [a, m]:
			always = always and w.nav.is_cell_walkable(w.nav.world_to_cell(x.position))
		moved = moved or _flat_dist(a.position, start) > 2.0
	check(always, "two minutes of wandering only ever on walkable cells")
	check(moved, "and they do move on now and then")
	check(_flat_dist(a.position, a.home) <= Balance.ANIMAL_ROAM_RADIUS + Balance.ANIMAL_ROAM_STEP_MAX,
		"within reach of their home")
	_free(w)


# --- Buildings and trees -----------------------------------------------------------------

func test_moves_away_from_a_new_building() -> void:
	var w: Dictionary = _world()
	var a: Animal = w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(60, 60)))
	var hut: Building = w.bm.place(HUT_SCENE, w.tribes[0], Vector2i(64, 58), 0, true)
	check(hut != null, "setup: hut placed")
	var centre: Vector3 = hut.center_world()
	check(_flat_dist(a.position, centre) < Balance.ANIMAL_BUILDING_AVOID, "setup: the hut stands close")
	_run(w, 40.0)
	check(_flat_dist(a.position, centre) >= Balance.ANIMAL_BUILDING_AVOID - 0.5,
		"it walked off beyond the avoid distance (%.1f m)" % _flat_dist(a.position, centre))
	var never_back: bool = true
	for i in range(int(60.0 / DT)):
		w.am.tick(DT)
		never_back = never_back and _flat_dist(a.position, centre) >= Balance.ANIMAL_BUILDING_AVOID - 0.5
	check(never_back, "and wanders on without coming near it again")
	_free(w)


func test_the_herd_keeps_together() -> void:
	var w: Dictionary = _world()
	var a: Animal = w.am.add_animal(Animal.Kind.STAG, w.nav.cell_to_world(Vector2i(44, 60)))
	for x in [60, 76]:
		w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(x, 60)), a.herd)
	var herd: Array = w.am.herds[a.herd]
	var spread_start: float = _spread(herd)
	_run(w, 180.0)
	var spread_end: float = _spread(herd)
	check(spread_end < Balance.ANIMAL_HERD_KEEP + 2.0 and spread_end < spread_start,
		"a scattered herd grazes its way back together (%.1f m -> %.1f m)" % [spread_start, spread_end])
	_free(w)


## Mean flat distance of the herd's animals from their centre.
func _spread(herd: Array) -> float:
	var c: Vector3 = Vector3.ZERO
	for x: Animal in herd:
		c += x.position
	c /= float(herd.size())
	var sum: float = 0.0
	for x: Animal in herd:
		sum += _flat_dist(x.position, c)
	return sum / float(herd.size())


func test_prefers_spots_near_trees() -> void:
	var w: Dictionary = _world()
	for z in range(52, 69, 2):
		for x in range(68, 76, 2):
			w.tm.spawn_tree(Vector2i(x, z), 3)
	var start: Vector3 = w.nav.cell_to_world(Vector2i(62, 60))
	for kind in [Animal.Kind.DEER, Animal.Kind.MONKEY]:
		var a: Animal = w.am.add_animal(kind, start)
		var east: int = 0
		for i in range(30):
			a.position = start
			a.state = Animal.State.GRAZE
			w.am._wander(a, false)
			if a.target.x > start.x:
				east += 1
		check(east >= 24, "%s heads for the trees in %d of 30 decisions" % [Animal.NAMES[kind], east])
	_free(w)


# --- Spawning ----------------------------------------------------------------------------

func _wooded_world() -> Dictionary:
	var w: Dictionary = _world()
	for z in range(20, 108, 3):
		for x in range(20, 108, 3):
			if (x * 7 + z * 13) % 5 < 2:
				w.tm.spawn_tree(Vector2i(x, z), 3)
	return w


func test_spawn_respects_trees_buildings_and_units_and_is_deterministic() -> void:
	var w: Dictionary = _wooded_world()
	var hut: Building = w.bm.place(HUT_SCENE, w.tribes[0], Vector2i(40, 40), 0, true)
	var brave: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(90, 90)))
	var count: int = w.am.spawn_herds(6)
	check(count > 0 and w.am.herds.size() > 0, "herds settle (%d animals)" % count)
	check(count <= w.am.animal_cap(), "never more than the trees feed")
	var positions: Array[Vector3] = []
	for herd in w.am.herds:
		var first: Animal = herd[0]
		var need: int = Balance.ANIMAL_SPAWN_TREES_MONKEY if first.is_monkey() \
			else Balance.ANIMAL_SPAWN_TREES_DEER
		check(w.tm.count_trees_near(first.home, Balance.ANIMAL_TREE_RADIUS + 4.0) >= need,
			"a herd lives near trees")
		var stags: int = 0
		for a: Animal in herd:
			positions.append(a.position)
			check(w.nav.is_cell_walkable(w.nav.world_to_cell(a.position)), "spawned on walkable ground")
			check(_flat_dist(a.position, hut.center_world()) > Balance.ANIMAL_SPAWN_BUILDING_CLEAR - 5.0,
				"away from buildings")
			check(_flat_dist(a.position, brave.position) > Balance.ANIMAL_SPAWN_UNIT_CLEAR - 5.0,
				"away from units")
			if a.kind == Animal.Kind.STAG:
				stags += 1
			check(a.health == a.max_health and a.max_health == Animal.max_health_of(a.kind),
				"full hit points")
		check(first.is_monkey() or stags == 1, "a deer herd has exactly one stag")
	# Same seed, same world: the same animals in the same places.
	var w2: Dictionary = _wooded_world()
	w2.bm.place(HUT_SCENE, w2.tribes[0], Vector2i(40, 40), 0, true)
	w2.um.spawn_unit(BRAVE_SCENE, 0, w2.nav.cell_to_world(Vector2i(90, 90)))
	w2.am.spawn_herds(6)
	var same: bool = w2.am.animals.size() == positions.size()
	for i in range(mini(positions.size(), w2.am.animals.size())):
		same = same and w2.am.animals[i].position.is_equal_approx(positions[i])
	check(same, "spawning is deterministic for the seed")
	_free(w)
	_free(w2)


func test_the_debug_battle_places_its_animals_between_the_fronts() -> void:
	# User request 2026-12-21: 40 animals in herds in the strip between the armies,
	# deterministic and without the tree rules of the normal spawn (a bare world).
	var counts: Array[int] = []
	var ids: Array = []
	for round_i in range(2):
		var w: Dictionary = _world()
		var c: Vector3 = w.nav.cell_to_world(TerrainData.center_cell(w.td))
		counts.append(w.am.spawn_herds_in_area(c, Vector2(9.0, 28.0), 40))
		var inside: bool = true
		var kinds: Dictionary = {}
		var pos: Array = []
		for a in w.am.animals:
			kinds[a.kind] = true
			pos.append(a.position)
			if absf(a.position.x - c.x) > 9.0 + 4.5 or absf(a.position.z - c.z) > 28.0 + 4.5:
				inside = false
		check(w.am.animals.size() == 40 and inside, "40 animals between the fronts (%d)" % w.am.animals.size())
		check(w.am.animal_cap() == 40, "births refill only up to the 40")
		check(kinds.size() >= 2, "a mix of herds")
		ids.append(pos)
		_free(w)
	check(counts[0] == 40 and ids[0] == ids[1], "same seed, same animals")


func test_the_global_rng_stream_is_untouched() -> void:
	seed(777)
	var expected: float = randf()
	seed(777)
	var w: Dictionary = _wooded_world()
	w.am.spawn_herds(4)
	_run(w, 20.0)
	check(randf() == expected, "spawning and 20 s of animal life draw nothing from randf()")
	_free(w)


# --- Neutral -----------------------------------------------------------------------------

func test_nobody_attacks_them() -> void:
	var w: Dictionary = _world()
	var a: Animal = w.am.add_animal(Animal.Kind.STAG, w.nav.cell_to_world(Vector2i(60, 60)))
	w.um.spawn_unit(WARRIOR_SCENE, 0, w.nav.cell_to_world(Vector2i(63, 60)))
	w.um.spawn_unit(WARRIOR_SCENE, 1, w.nav.cell_to_world(Vector2i(60, 70)))
	for i in range(90):
		w.um.tick(DT)
		w.am.tick(DT)
	check(a.health == a.max_health, "warriors of two tribes nearby leave the stag unharmed")
	var listed: bool = false
	for u in w.um.units:
		listed = listed or is_same(u, a)
	check(not listed, "an animal is no unit (combat scans, AI and spells never see it)")
	check(not ("tribe_id" in a), "and belongs to no tribe")
	var returned: bool = false
	for u in w.um.get_units_in_radius(a.position, 30.0):
		returned = returned or is_same(u, a)
	check(not returned, "unit queries never return it")
	_free(w)


func test_hit_points() -> void:
	check(Animal.max_health_of(Animal.Kind.DEER) == Balance.ANIMAL_HP_DEER, "hind hit points")
	check(Animal.max_health_of(Animal.Kind.STAG) == Balance.ANIMAL_HP_STAG, "stag hit points")
	check(Animal.max_health_of(Animal.Kind.MONKEY) == Balance.ANIMAL_HP_MONKEY, "monkey hit points")
	var w: Dictionary = _world()
	var a: Animal = w.am.add_animal(Animal.Kind.MONKEY, w.nav.cell_to_world(Vector2i(60, 60)))
	check(not a.take_damage(10) and a.health == Balance.ANIMAL_HP_MONKEY - 10, "damage lowers the hit points")
	check(a.take_damage(1000) and a.health == 0 and not a.is_alive(), "never below 0, then it is dead")
	var pos: Vector3 = a.position
	w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(58, 60)))
	_run(w, 1.0)
	check(a.position == pos and not a.is_moving() and a.is_corpse(), "a dead animal lies there, it neither moves nor flees")
	check(Balance.ANIMAL_HP_DEER == 30 and Balance.ANIMAL_HP_STAG == 30 and Balance.ANIMAL_HP_MONKEY == 20,
		"hit points as the user set them (2026-12-21)")
	_free(w)


func test_click_body_on_its_own_layer() -> void:
	var w: Dictionary = _world()
	var a: Animal = w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(60, 60)))
	check(a.body != null and a.body.collision_layer == AnimalManager.COLLISION_LAYER,
		"a click body on the animal layer")
	check(AnimalManager.COLLISION_LAYER & (SelectionManager.TERRAIN_MASK | SelectionManager.BUILDING_MASK | 4) == 0,
		"not shared with terrain, buildings or trees")
	check(a.body.get_meta("animal") == a, "the body names its animal")
	w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(55, 60)))
	_run(w, 1.0)
	check(a.body.position.is_equal_approx(a.position), "the body follows the animal")
	_free(w)


# --- Worlds and sprites -----------------------------------------------------------------

func test_dornwildnis_and_the_skirmish_maps_have_animals() -> void:
	var look: WorldLook = WorldLook.for_map(WorldDornwildnis.MAP_ID)
	check(look.animal_density > 0.0, "the Dornwildnis has animals")
	var td: TerrainData = TerrainData.new(MapGenerator.LARGE_SIZE)
	var herds: int = AnimalManager.herd_count(td, look.animal_density)
	check(herds >= 8 and herds <= 16, "about a dozen herds there (%d)" % herds)
	check(AnimalManager.animals_wanted(MatchConfig.mission(&"wolf_1"), look), "the mission gets its animals")
	check(not AnimalManager.animals_wanted(MatchConfig.mission(&"wolf_1"), look, true), "never behind the menu")
	var bare: WorldLook = WorldLook.new()
	bare.animal_density = 0.0
	check(AnimalManager.animals_wanted(MatchConfig.debug_battle(), bare),
		"the debug battle gets its animals on any world (user request 2026-12-21)")
	for map_id in MapGenerator.map_ids():
		var map_look: WorldLook = WorldLook.for_map(map_id)
		var config: MatchConfig = MatchConfig.skirmish(2, map_id)
		check(config.animals, "skirmish animals are on by default (plans/10p stage 5)")
		if map_id == MapGenerator.VOLCANO_WORLD:
			check(map_look.animal_density == 0.0 and not AnimalManager.animals_wanted(config, map_look),
				"none on the volcano world")
		else:
			check(map_look.animal_density == Balance.ANIMAL_DENSITY_SKIRMISH
				and AnimalManager.animals_wanted(config, map_look),
				"%s has its animals" % map_id)
			check(AnimalManager.herd_count(TerrainData.new(MapGenerator.map_size(map_id)),
				map_look.animal_density) >= 2, "at least two herds on %s" % map_id)
			config.animals = false
			check(not AnimalManager.animals_wanted(config, map_look), "none when turned off")
	var on: MatchConfig = MatchConfig.skirmish(2)
	check(MatchConfig.from_dict(on.to_dict()).animals and not MatchConfig.from_dict({}).animals,
		"the switch is saved with the match (old saves: off)")
	var survival: MatchConfig = MatchConfig.survival()
	survival.animals = true
	check(not AnimalManager.animals_wanted(survival, WorldLook.for_map(MapGenerator.DEFAULT_MAP)),
		"no animals in the survival modes")


func test_sheets_load_in_the_renderer() -> void:
	var r: AnimalRenderer = AnimalRenderer.new()
	r.setup(null)
	for kind in Animal.SPRITE_KINDS:
		check(r.has_kind(kind), "sheets of %s load" % kind)
		var anims: Array = r.animations_of(kind)
		check(anims.has(Animal.ANIM_EAT) and anims.has(Animal.ANIM_WALK), "%s eats and walks" % kind)
		var manifest: Dictionary = AssetLibrary.json("animals/%s/manifest.json" % kind)
		# The stag in 112 px cells since 2026-12-21: with its antlers it would not fit a throw (fly).
		var expect: int = 64 if kind == &"monkey" else (112 if kind == &"stag" else 96)
		for anim in [Animal.ANIM_FLY, Animal.ANIM_ROLL, Animal.ANIM_DEAD]:
			check(anims.has(anim), "%s has the sheet %s" % [kind, anim])
		check(int(manifest.get("frame_width", 0)) == expect and int(manifest.get("frame_height", 0)) == expect,
			"%s cells %d px" % [kind, expect])
	r.free()


# --- Reproduction (user spec 2026-12-21) ---------------------------------------------------

## Trees every 6 cells over the whole test map (the herds' cells stay free).
func _grove(w: Dictionary) -> void:
	for z in range(8, w.td.size - 8, 6):
		for x in range(8, w.td.size - 8, 6):
			if w.td.in_disc(Vector2i(x, z)):
				w.tm.spawn_tree(Vector2i(x, z), 3)


## A deer herd at (60, 60): a stag and `hinds` hinds.
func _deer_herd(w: Dictionary, hinds: int) -> int:
	var stag: Animal = w.am.add_animal(Animal.Kind.STAG, w.nav.cell_to_world(Vector2i(59, 59)))
	for i in range(hinds):
		w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(60 + i % 2, 61 - i / 2)), stag.herd)
	return stag.herd


## Lets herd `h` feed (start_feeding) and runs until its young is born (at most
## `seconds`). Returns the young one, or null.
func _feed_young(w: Dictionary, h: int, seconds: float = 40.0) -> Animal:
	var before: int = w.am.animals.size()
	if w.am.start_feeding(h) == null:
		return null
	for i in range(int(seconds / DT)):
		w.am.tick(DT)
		if w.am.animals.size() > before:
			return w.am.animals[w.am.animals.size() - 1]
	return null


## The one tree at `cell` (stage `stage`) in an otherwise empty world.
func _lone_tree(w: Dictionary, cell: Vector2i, stage: int) -> TreeResource:
	w.tm.spawn_tree(cell, stage)
	return w.tm.tree_at(cell)


func test_a_calm_herd_with_room_gets_a_young_one() -> void:
	var w: Dictionary = _world()
	_grove(w)
	var h: int = _deer_herd(w, 1)
	w.am.fixed_capacity = 0
	check(w.am.start_feeding(h) == null, "no room in the world (capacity 0): no young")
	w.am.fixed_capacity = 10
	var mother: Animal = w.am.herds[h][1]
	mother.state = Animal.State.FLEE
	check(w.am.start_feeding(h) == null, "not while the herd flees")
	mother.state = Animal.State.GRAZE
	var young: Animal = _feed_young(w, h)
	check(young != null and young.herd == h and (w.am.herds[h] as Array).has(young),
		"after eating a young one is born into the herd")
	check(young != null and young.age < 0.1 and not young.is_grown()
		and young.size_scale() < Balance.ANIMAL_YOUNG_SCALE + 0.01,
		"it starts small")
	check(young != null and young.health == young.max_health and _flat_dist(young.position, mother.position) < 2.0,
		"at its mother's side, at full health")
	check(young != null and w.nav.is_cell_walkable(w.nav.world_to_cell(young.position)), "on walkable ground")
	_free(w)
	# One grown animal is no pair; a building close by keeps them from it.
	w = _world()
	_grove(w)
	w.am.fixed_capacity = 10
	var lone: Animal = w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(60, 60)))
	var calf: Animal = w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(61, 60)), lone.herd)
	calf.age = 10.0
	check(w.am.start_feeding(lone.herd) == null, "a single grown animal gets no young")
	_free(w)
	w = _world()
	_grove(w)
	w.am.fixed_capacity = 10
	var near: int = _deer_herd(w, 2)
	w.bm.place(HUT_SCENE, w.tribes[0], Vector2i(66, 58), 0, true)
	check(w.am.start_feeding(near) == null, "no young with a building close by")
	_free(w)


## User spec 2026-12-22: ferns count for the animals (room and cover), and they feed on
## those that hold wood, never on young ones.
func test_ferns_feed_the_animals() -> void:
	var fern: TreeResource.TreeType = TreeResource.TreeType.FERN
	var w: Dictionary = _world()
	for i in range(8):
		w.tm.spawn_tree(Vector2i(30 + i * 2, 90), 1 + i % 4, fern)
	check(w.am.animal_cap() == 4, "eight ferns of any size carry four animals (%d)" % w.am.animal_cap())
	check(w.am._trees_near(w.nav.cell_to_world(Vector2i(36, 90))) == 8, "and are cover like trees")
	_free(w)
	w = _world()
	w.am.fixed_capacity = 10
	var h: int = _deer_herd(w, 2)
	var plant: TreeResource = w.tm.spawn_tree(Vector2i(63, 60), 3, fern)
	check(w.am.start_feeding(h) == null, "a young fern without wood is no food")
	plant.set_stage(4)
	var mother: Animal = w.am.start_feeding(h)
	check(mother != null and mother.feed_tree == plant, "the full-grown one is")
	check(w.tm.browse_tree(plant) == 1 and not w.tm.has_tree_at(Vector2i(63, 60)), "eaten it is gone")
	_free(w)


func test_no_young_without_a_tree_to_eat_from() -> void:
	var w: Dictionary = _world()
	w.am.fixed_capacity = 10
	var h: int = _deer_herd(w, 2)
	check(w.am.start_feeding(h) == null, "no tree at all: no young")
	var far: TreeResource = _lone_tree(w, Vector2i(60, 60 + int(Balance.ANIMAL_FEED_RADIUS) + 6), 3)
	check(w.am.start_feeding(h) == null and far.stage == 3, "a tree beyond ANIMAL_FEED_RADIUS does not count")
	_free(w)
	w = _world()
	w.am.fixed_capacity = 10
	h = _deer_herd(w, 2)
	var sapling: TreeResource = _lone_tree(w, Vector2i(63, 60), 0)
	check(sapling != null and sapling.wood_yield() == 0 and w.am.start_feeding(h) == null,
		"a sapling without wood does not feed them")
	_free(w)
	w = _world()
	w.am.fixed_capacity = 10
	h = _deer_herd(w, 2)
	var claimed: TreeResource = _lone_tree(w, Vector2i(63, 60), 3)
	var cutter: RefCounted = RefCounted.new()
	claimed.add_claimer(cutter)
	check(w.am.start_feeding(h) == null, "a tree a woodcutter claimed is left to him")
	claimed.remove_claimer(cutter)
	claimed.ignite()
	check(w.am.start_feeding(h) == null, "nor do they eat from a burning tree")
	_free(w)


func test_eating_takes_one_wood_and_the_tree_shrinks() -> void:
	var w: Dictionary = _world()
	w.am.fixed_capacity = 10
	var h: int = _deer_herd(w, 2)
	var tree: TreeResource = _lone_tree(w, Vector2i(64, 60), 3)
	var mother: Animal = w.am.start_feeding(h)
	check(mother != null and mother.state == Animal.State.FEED and mother.feed_tree == tree,
		"the mother sets off to the tree next to the herd")
	var at_tree: bool = false
	var eating_seen: bool = false
	for i in range(int(4.0 / DT)):
		w.am.tick(DT)
		if not mother.is_moving() and mother.state == Animal.State.FEED:
			at_tree = at_tree or _flat_dist(mother.position, tree.position) <= Balance.ANIMAL_FEED_REACH
			eating_seen = eating_seen or mother.anim_name() == &"eat"
	check(at_tree and eating_seen, "she stands beside the tree and eats")
	check(w.nav.is_cell_walkable(w.nav.world_to_cell(mother.position)), "on a walkable cell beside it")
	check(tree.stage == 3 and w.am.animals.size() == 3, "while she eats the tree keeps its wood")
	var young: Animal = null
	for i in range(int((Balance.ANIMAL_FEED_TIME + 2.0) / DT)):
		w.am.tick(DT)
		if w.am.animals.size() > 3:
			young = w.am.animals[3]
			break
	check(young != null, "after ANIMAL_FEED_TIME the young is born")
	check(is_instance_valid(tree) and tree.stage == 2 and tree.wood_yield() == 2,
		"the tree lost one wood and is a stage smaller")
	check(mother.state == Animal.State.GRAZE and mother.feed_tree == null, "she grazes on")
	_free(w)
	# The last wood fells the tree.
	w = _world()
	w.am.fixed_capacity = 10
	h = _deer_herd(w, 2)
	var small: TreeResource = _lone_tree(w, Vector2i(63, 60), 1)
	check(small.wood_yield() == 1, "setup: a tree with one wood")
	check(_feed_young(w, h) != null, "a young from its last wood")
	check(w.tm.tree_at(Vector2i(63, 60)) == null, "the eaten-up tree is gone")
	check(w.am.start_feeding(h) == null, "and feeds no further young")
	_free(w)


func test_they_eat_from_a_thorn_bush_too() -> void:
	# A thorn bush closes the cells around it: she eats from the ring outside them.
	for side in [Vector2i(5, 0), Vector2i(4, 4), Vector2i(0, -5)]:
		var w: Dictionary = _world()
		w.am.fixed_capacity = 10
		var h: int = _deer_herd(w, 2)
		var bush: TreeResource = w.tm.spawn_tree(Vector2i(60, 60) + side, 2, TreeResource.TreeType.THORN)
		check(bush.blocked_cells() > 0, "setup: the bush blocks cells")
		var young: Animal = _feed_young(w, h)
		check(young != null and is_instance_valid(bush) and bush.stage == 1,
			"a young from a thorn bush at %s, the bush a stage smaller" % side)
		var on_ground: bool = true
		for a: Animal in w.am.animals:
			on_ground = on_ground and w.nav.is_cell_walkable(w.nav.world_to_cell(a.position))
		check(on_ground, "nobody stands inside the bush (%s)" % side)
		_free(w)


func test_feeding_breaks_off_without_a_young() -> void:
	# Flight: a unit comes, she runs, the tree keeps its wood, no young.
	var w: Dictionary = _world()
	w.am.fixed_capacity = 10
	var h: int = _deer_herd(w, 2)
	var tree: TreeResource = _lone_tree(w, Vector2i(64, 60), 3)
	var mother: Animal = w.am.start_feeding(h)
	_run(w, 3.0)
	w.um.spawn_unit(BRAVE_SCENE, 0, mother.position + Vector3(3.0, 0.0, 0.0))
	_run(w, Balance.ANIMAL_FEED_TIME + 2.0)
	check(mother.feed_tree == null and mother.state != Animal.State.FEED, "a fleeing mother stops eating")
	check(tree.stage == 3 and w.am.animals.size() == 3, "the tree keeps its wood, no young")
	_free(w)
	# A woodcutter claims her tree while she eats.
	w = _world()
	w.am.fixed_capacity = 10
	h = _deer_herd(w, 2)
	tree = _lone_tree(w, Vector2i(64, 60), 3)
	mother = w.am.start_feeding(h)
	_run(w, 4.0)
	var cutter: RefCounted = RefCounted.new()
	tree.add_claimer(cutter)
	_run(w, Balance.ANIMAL_FEED_TIME + 2.0)
	check(mother.state == Animal.State.GRAZE and tree.stage == 3 and w.am.animals.size() == 3,
		"a claimed tree: she leaves it, no young")
	tree.remove_claimer(cutter)
	_free(w)
	# The tree is felled under her nose.
	w = _world()
	w.am.fixed_capacity = 10
	h = _deer_herd(w, 2)
	tree = _lone_tree(w, Vector2i(64, 60), 3)
	mother = w.am.start_feeding(h)
	_run(w, 4.0)
	w.tm._remove_tree(tree)
	_run(w, Balance.ANIMAL_FEED_TIME + 2.0)
	check(mother.state == Animal.State.GRAZE and mother.feed_tree == null and w.am.animals.size() == 3,
		"a vanished tree: she grazes on, no young")
	_free(w)


func test_the_young_grow_up() -> void:
	var w: Dictionary = _world()
	_grove(w)
	var h: int = _deer_herd(w, 2)
	w.am.fixed_capacity = 4
	var young: Animal = _feed_young(w, h)
	young.kind = Animal.Kind.STAG
	check(young.sprite_kind() == &"deer", "a young stag has no antlers yet")
	var half: float = Balance.ANIMAL_GROW_TIME * 0.5
	for i in range(int(half)):
		w.am.tick(1.0)
	check(young.size_scale() > Balance.ANIMAL_YOUNG_SCALE + 0.1 and young.size_scale() < 0.95,
		"half grown, half the size gain (%.2f)" % young.size_scale())
	for i in range(int(half) + 2):
		w.am.tick(1.0)
	check(young.is_grown() and young.size_scale() == 1.0 and young.sprite_kind() == &"stag",
		"grown after ANIMAL_GROW_TIME: full size, antlers")
	_free(w)


func test_a_full_herd_splits_and_the_half_moves_off() -> void:
	var w: Dictionary = _world()
	_grove(w)
	var h: int = _deer_herd(w, Balance.ANIMAL_DEER_HERD_MAX - 1)
	w.am.fixed_capacity = 20
	check((w.am.herds[h] as Array).size() == Balance.ANIMAL_DEER_HERD_MAX, "setup: the herd is full")
	var young: Animal = _feed_young(w, h)
	check(young != null, "a full herd still gets a young one")
	check(w.am.herds.size() == 2, "and splits")
	var moved: Array = w.am.herds[1]
	check(moved.size() >= 2 and not moved.has(young), "at least two grown animals leave, the young stays")
	check((w.am.herds[h] as Array).size() + moved.size() == Balance.ANIMAL_DEER_HERD_MAX + 1,
		"no animal is lost in the split")
	var all_walk: bool = true
	for b: Animal in moved:
		all_walk = all_walk and b.herd == 1 and b.state == Animal.State.WANDER and b.is_moving()
	check(all_walk, "the leavers walk off together")
	var always: bool = true
	for i in range(int(90.0 / DT)):
		w.am.tick(DT)
		for b: Animal in w.am.animals:
			always = always and w.nav.is_cell_walkable(w.nav.world_to_cell(b.position))
	check(always, "on walkable cells the whole way")
	var old_c: Vector3 = _centre_of(w.am.herds[h])
	var new_c: Vector3 = _centre_of(moved)
	check(_flat_dist(old_c, new_c) >= AnimalManager.HERD_SPACING,
		"the new herd lives apart (%.1f m)" % _flat_dist(old_c, new_c))
	_free(w)


func test_a_monkey_herd_holds_six_and_needs_four_trees() -> void:
	check(Balance.ANIMAL_SPAWN_TREES_MONKEY == 4, "monkeys settle where four trees stand")
	var w: Dictionary = _world()
	_grove(w)
	w.am.fixed_capacity = 20
	var h: int = w.am.add_animal(Animal.Kind.MONKEY, w.nav.cell_to_world(Vector2i(59, 59))).herd
	for i in range(4):
		w.am.add_animal(Animal.Kind.MONKEY, w.nav.cell_to_world(Vector2i(60 + i % 2, 61 - i / 2)), h)
	check(_feed_young(w, h) != null and (w.am.herds[h] as Array).size() == 6 and w.am.herds.size() == 1,
		"five monkeys and a young one stay together")
	_free(w)


func test_a_herd_without_room_splits_later() -> void:
	var w: Dictionary = _world()
	_lone_tree(w, Vector2i(62, 62), 3)   # to eat from, but no second place with two trees
	w.am.fixed_capacity = 20
	var h: int = _deer_herd(w, Balance.ANIMAL_DEER_HERD_MAX - 1)
	check(_feed_young(w, h) != null and w.am.herds.size() == 1, "no place to go: the herd stays whole")
	w.am._birth_timers[h] = 0.0
	w.am._tick_population(DT)
	check(w.am.herds.size() == 1 and (w.am.herds[h] as Array).size() == Balance.ANIMAL_DEER_HERD_MAX + 1,
		"still none at the next birth time")
	_grove(w)   # the forest has grown
	w.am._birth_timers[h] = 0.0
	w.am._tick_population(DT)
	check(w.am.herds.size() == 2 and (w.am.herds[1] as Array).size() >= 2, "with trees around it splits after all")
	check((w.am.herds[h] as Array).size() <= Balance.ANIMAL_DEER_HERD_MAX, "and is small enough to breed again")
	_free(w)


func _centre_of(herd: Array) -> Vector3:
	var c: Vector3 = Vector3.ZERO
	for b: Animal in herd:
		c += b.position
	return c / float(maxi(1, herd.size()))


func test_the_population_grows_to_the_capacity_and_stops() -> void:
	var w: Dictionary = _world()
	_grove(w)
	var start: int = w.am.spawn_herds(3)
	check(w.am.animal_cap() == w.tm.trees.size() / 2, "the world feeds one animal per two trees (%d)" % w.am.animal_cap())
	w.am.fixed_capacity = 12   # few, so that half an hour fills the world
	var most: int = 0
	for i in range(int(1800.0 / 0.25)):
		w.am.tick(0.25)
		most = maxi(most, w.am.alive_count())
	check(most <= w.am.animal_cap(), "never more than the world feeds (%d of %d)" % [most, w.am.animal_cap()])
	check(w.am.alive_count() > start, "the herds grew (%d -> %d)" % [start, w.am.alive_count()])
	var largest: bool = true
	for herd in w.am.herds:
		largest = largest and (herd as Array).size() <= Balance.ANIMAL_MONKEY_HERD_MAX + 3
	check(largest, "no herd grows past its largest size (it splits)")
	_free(w)


func test_the_dead_leave_the_world() -> void:
	var w: Dictionary = _world()
	var h: int = _deer_herd(w, 2)
	var removed: Array = []
	w.am.animal_removed.connect(func(a: Animal) -> void: removed.append(a))
	var r: AnimalRenderer = AnimalRenderer.new()
	r.setup(w.am)
	for b: Animal in w.am.animals:
		r._register(b)
	var victim: Animal = w.am.herds[h][1]
	check(victim.take_damage(victim.max_health) and not victim.is_alive(), "lethal damage kills it")
	w.am.tick(DT)
	check(victim.is_corpse() and w.am.animals.has(victim) and not (w.am.herds[h] as Array).has(victim),
		"it lies there as a corpse, no longer part of its herd")
	check(victim.body == null and victim.anim_name() == Animal.ANIM_DEAD and w.am.alive_count() == 2,
		"no click body, the dead sheet, not counted among the living")
	_run(w, Balance.CORPSE_DURATION - 0.2)
	check(w.am.animals.has(victim) and is_zero_approx(victim.lift) and removed.is_empty(),
		"it lies Balance.CORPSE_DURATION")
	_run(w, 0.2 + Balance.CORPSE_SINK_DURATION * 0.5)
	check(victim.lift < -0.1 and w.am.animals.has(victim), "then it sinks into the ground")
	_run(w, Balance.CORPSE_SINK_DURATION * 0.5 + 2.0 * DT)
	check(not w.am.animals.has(victim), "and leaves the world when it has sunk")
	check(removed == [victim] and victim.body == null, "announced once, click body gone")
	var slots: Array = r._kinds[&"deer"].slots
	var stag_slots: Array = r._kinds[&"stag"].slots
	check(slots.size() == 1 and stag_slots.size() == 1, "its sprite slot is free again")
	var consistent: bool = true
	for b: Animal in w.am.animals:
		var k: Array = r._kinds[b.sprite_kind()].slots
		consistent = consistent and b._render_slot >= 0 and k[b._render_slot] == b
	check(consistent and victim._render_slot == -1, "the other animals keep valid slots")
	for b: Animal in w.am.herds[h].duplicate():
		b.take_damage(1000)
	w.am.tick(DT)
	w.am.fixed_capacity = 10
	check((w.am.herds[h] as Array).is_empty() and w.am.start_feeding(h) == null and w.am.herds.size() == 1,
		"a herd that died out stays empty")
	r.free()
	_free(w)


func test_a_hunted_out_world_gets_immigrants_out_of_reach() -> void:
	var w: Dictionary = _world()
	_grove(w)
	w.am.immigration = true   # a mission that asks for it (MatchConfig.animal_immigration)
	w.am.spawn_herds(4)
	var cap: int = w.am.animal_cap()
	for a: Animal in w.am.animals:
		a.take_damage(1000)
	var brave: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(64, 64)))
	w.am.tick(DT)
	check(w.am.alive_count() == 0, "setup: all hunted down")
	for i in range(int((Balance.ANIMAL_IMMIGRATION_TIME + 1.0) / 0.5)):
		w.am.tick(0.5)
	var came: int = w.am.alive_count()
	check(came >= Balance.ANIMAL_DEER_HERD_MIN and came <= Balance.ANIMAL_MONKEY_HERD_MIN,
		"after ANIMAL_IMMIGRATION_TIME a small herd came in (%d)" % came)
	var count_before: int = w.am.alive_count()
	var n: int = w.am.immigrate()
	var far: bool = true
	for a: Animal in w.am.animals.slice(w.am.animals.size() - n):
		far = far and _flat_dist(a.position, brave.position) >= Balance.ANIMAL_SPAWN_UNIT_CLEAR - 5.0
	check(n > 0 and w.am.alive_count() == count_before + n and far, "immigrants appear away from units")
	check(w.am.animal_cap() == cap, "the world's capacity stays")
	_free(w)


func test_no_immigrants_while_the_world_is_well_stocked() -> void:
	var w: Dictionary = _world()
	_grove(w)
	w.am.immigration = true
	w.am.spawn_herds(3)
	var herds: int = w.am.herds.size()
	w.am.fixed_capacity = w.am.alive_count()   # full: no births, no splits
	for i in range(int((Balance.ANIMAL_IMMIGRATION_TIME * 2.0) / 0.5)):
		w.am.tick(0.5)
	check(w.am.herds.size() == herds, "no new herd while half the capacity or more lives")
	_free(w)


## User spec 2026-12-21: new animals only from births — dead is dead, unless a match
## (a later campaign mission) asks for immigrants; a skirmish never does.
func test_dead_is_dead_without_the_immigration_switch() -> void:
	var w: Dictionary = _world()
	_grove(w)
	w.am.spawn_herds(4)
	check(not w.am.immigration, "immigration is off by default")
	for a: Animal in w.am.animals:
		a.take_damage(1000)
	for i in range(int((Balance.ANIMAL_IMMIGRATION_TIME * 2.0 + 1.0) / 0.5)):
		w.am.tick(0.5)
	check(w.am.alive_count() == 0 and w.am.animals.is_empty(), "no herd wanders in: dead is dead")
	_free(w)


func test_immigration_only_where_the_match_asks_for_it() -> void:
	var config: MatchConfig = MatchConfig.new()
	config.mode = MatchConfig.Mode.MISSION
	check(not AnimalManager.immigration_wanted(config), "off by default")
	config.animal_immigration = true
	check(AnimalManager.immigration_wanted(config), "a mission may switch it on")
	config.mode = MatchConfig.Mode.SKIRMISH
	check(not AnimalManager.immigration_wanted(config), "never in a skirmish")
	check(not AnimalManager.immigration_wanted(null), "no config, no immigrants")
	config.mode = MatchConfig.Mode.MISSION
	check(MatchConfig.from_dict(config.to_dict()).animal_immigration, "the switch is saved with the match")
	check(not MatchConfig.from_dict({}).animal_immigration, "older saves: off")


# --- Exhaustion and harm (plans/10p stage 1) ---------------------------------------------------

func test_a_fleeing_animal_tires_after_its_sprint() -> void:
	var w: Dictionary = _world()
	var a: Animal = w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(16, 64)))
	var east: Vector3 = Vector3(1.0, 0.0, 0.0)
	var t: float = 0.0
	while t < Balance.ANIMAL_SPRINT_TIME - 0.2:
		if not a.is_moving():
			w.am.start_flee(a, east)   # kept on the run, as by a pursuer
		w.am.tick(DT)
		t += DT
	check(not a.is_exhausted() and a.speed == Balance.ANIMAL_FLEE_SPEED_DEER, "it still sprints just before its sprint time")
	for i in range(int(0.4 / DT)):
		if not a.is_moving():
			w.am.start_flee(a, east)
		w.am.tick(DT)
	check(a.is_exhausted() and a.speed == Balance.ANIMAL_WALK_SPEED_DEER,
		"after ANIMAL_SPRINT_TIME it flees at walking pace only")
	check(a.anim_rate() == 1.0, "and its legs move at walking pace")
	w.am.start_flee(a, east)
	check(a.speed == Balance.ANIMAL_WALK_SPEED_DEER, "a new flight while exhausted is no sprint either")
	check(a.flight_speed() < Balance.BRAVE_SPEED, "an exhausted animal is slower than a brave")
	_run(w, Balance.ANIMAL_EXHAUST_TIME - 1.0)
	check(a.is_exhausted(), "exhausted for ANIMAL_EXHAUST_TIME, calm or not")
	_run(w, 1.5)
	check(not a.is_exhausted() and a.sprint_left == Balance.ANIMAL_SPRINT_TIME, "then its sprint is full again")
	w.am.start_flee(a, -east)
	check(a.speed == Balance.ANIMAL_FLEE_SPEED_DEER, "and it sprints again")
	_free(w)


func test_a_short_flight_does_not_tire_and_calm_refills_the_sprint() -> void:
	var w: Dictionary = _world()
	var a: Animal = w.am.add_animal(Animal.Kind.MONKEY, w.nav.cell_to_world(Vector2i(40, 64)))
	w.am.start_flee(a, Vector3(1.0, 0.0, 0.0))
	_run(w, 2.0)
	check(a.sprint_left < Balance.ANIMAL_SPRINT_TIME and not a.is_exhausted(), "a short sprint uses part of it")
	_run(w, Balance.ANIMAL_FLEE_DISTANCE / Balance.ANIMAL_FLEE_SPEED_MONKEY + Balance.ANIMAL_CALM_TIME + 1.0)
	check(a.state != Animal.State.FLEE and a.sprint_left == Balance.ANIMAL_SPRINT_TIME,
		"calm again, its sprint is full")
	_free(w)


func test_hurt_makes_it_flee_and_a_kill_names_the_killer_once() -> void:
	var w: Dictionary = _world()
	var h: int = _deer_herd(w, 2)
	var kills: Array = []
	w.am.animal_killed.connect(func(a: Animal, killer: Node) -> void: kills.append([a, killer]))
	var hind: Animal = w.am.herds[h][1]
	var brave: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, hind.position + Vector3(-1.0, 0.0, 0.0))
	check(not w.am.hurt(hind, 10, brave) and hind.health == Balance.ANIMAL_HP_DEER - 10, "a hit lowers its hit points")
	check(hind.state == Animal.State.FLEE and hind.target.x > hind.position.x, "it flees from the striker")
	var alarmed: bool = true
	for b: Animal in w.am.herds[h]:
		alarmed = alarmed and b.state == Animal.State.FLEE
	check(alarmed, "and its herd runs along")
	check(brave.health == brave.max_health, "it never strikes back")
	check(w.am.hurt(hind, 1000, brave) and not hind.is_alive(), "lethal harm kills it")
	check(kills.size() == 1 and kills[0][0] == hind and kills[0][1] == brave, "animal_killed names the killer")
	check(not w.am.hurt(hind, 10, brave) and kills.size() == 1, "the dead take no more harm, no second kill")
	var monkey: Animal = w.am.add_animal(Animal.Kind.MONKEY, w.nav.cell_to_world(Vector2i(30, 30)))
	check(w.am.hurt(monkey, Balance.ANIMAL_HP_MONKEY, null, monkey.position) and kills[1][1] == null,
		"harm without a striker (spell, lava) kills without a killer")
	check(not w.am.hurt(w.am.herds[h][0], 0, brave), "zero damage does nothing")
	check(hind.is_corpse() and monkey.is_corpse() and not (w.am.herds[h] as Array).has(hind),
		"the dead lie there as corpses and leave their herd at once")
	_free(w)


func test_a_mother_killed_while_feeding_leaves_the_tree_its_wood() -> void:
	var w: Dictionary = _world()
	_grove(w)
	var h: int = _deer_herd(w, 2)
	w.am.fixed_capacity = 10
	var mother: Animal = w.am.start_feeding(h)
	check(mother != null, "setup: the mother goes feeding")
	var tree: TreeResource = mother.feed_tree
	var wood: int = tree.wood_yield()
	_run(w, 3.0)
	w.am.hurt(mother, 1000)
	_run(w, Balance.ANIMAL_FEED_TIME + 15.0)
	check(is_instance_valid(tree) and tree.wood_yield() == wood, "the tree keeps its wood")
	check(w.am.animals.size() == 2, "and no young is born")
	_free(w)


# --- Harm like the units' (plans/10p stage 1b) -----------------------------------------------

func test_fire_drives_it_on_and_burns_it_to_death() -> void:
	var w: Dictionary = _world()
	var h: int = _deer_herd(w, 2)
	var kills: Array = []
	w.am.animal_killed.connect(func(a: Animal, killer: Node) -> void: kills.append([a, killer]))
	var hind: Animal = w.am.herds[h][1]
	hind.exhausted_left = 20.0   # even a tired animal runs from the fire
	var brave: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(20, 20)))
	var fire: Vector3 = hind.position + Vector3(-1.5, 0.0, 0.0)
	w.am.ignite(hind, fire, brave)
	check(hind.is_burning() and hind.health == Balance.ANIMAL_HP_DEER - Balance.LAVA_CONTACT_DAMAGE,
		"the first touch costs LAVA_CONTACT_DAMAGE and it burns")
	w.am.ignite(hind, fire, brave)
	check(hind.health == Balance.ANIMAL_HP_DEER - Balance.LAVA_CONTACT_DAMAGE, "touching it again only refreshes the fire")
	check(hind.state == Animal.State.FLEE and hind.target.x > hind.position.x
		and is_equal_approx(hind.speed, hind.flee_speed()), "it runs from the fire, flat out though tired")
	var alarmed: bool = true
	for b: Animal in w.am.herds[h]:
		alarmed = alarmed and b.state == Animal.State.FLEE
	check(alarmed, "its herd runs along")
	_run(w, Balance.BURN_DURATION)
	check(hind.is_corpse() and not hind.is_burning(), "BURN_TOTAL_DAMAGE is more than any animal has")
	check(kills.size() == 1 and kills[0][0] == hind and kills[0][1] == brave, "who lit it is the killer")
	var monkey: Animal = w.am.add_animal(Animal.Kind.MONKEY, w.nav.cell_to_world(Vector2i(30, 80)))
	w.am.ignite(monkey, monkey.position, null, false)
	check(monkey.is_burning() and monkey.health == Balance.ANIMAL_HP_MONKEY, "a scorch has no contact hit")
	_run(w, 0.5)
	check(monkey.health < Balance.ANIMAL_HP_MONKEY and monkey.is_moving(), "but it burns and runs")
	_free(w)


func test_a_thrown_animal_flies_lands_hurt_and_tumbles_on() -> void:
	var w: Dictionary = _world()
	var a: Animal = w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(50, 64)))
	var start: Vector3 = a.position
	w.am.throw_animal(a, Vector3(4.0, 9.0, 0.0), 7)
	check(a.state == Animal.State.FLY and a.anim_name() == Animal.ANIM_FLY, "thrown: it flies (sheet fly)")
	_run(w, 0.4)
	check(a.lift > 1.0 and a.position.x > start.x and is_equal_approx(a.position.y, 5.0),
		"in an arc over the ground (lift), its ground point moves along")
	var peak: float = 0.0
	var rolled: bool = false
	for i in range(int(3.0 / DT)):
		w.am.tick(DT)
		peak = maxf(peak, a.lift)
		rolled = rolled or a.state == Animal.State.ROLL
	check(peak <= Balance.LIFT_MAX_HEIGHT + 0.01, "never above the throw ceiling")
	check(rolled, "it landed and tumbled on with its momentum")
	# The fall costs 7; the short momentum roll after it (ROLL_DPS) a point or two more.
	check(a.is_alive() and a.health <= Balance.ANIMAL_HP_DEER - 7 and a.health >= Balance.ANIMAL_HP_DEER - 10,
		"the fall damage hurt it (%d)" % a.health)
	check(a.state != Animal.State.FLY and a.state != Animal.State.ROLL and is_zero_approx(a.lift),
		"then it gets up")
	check(w.nav.is_cell_walkable(w.nav.world_to_cell(a.position)), "on walkable ground")
	var b: Animal = w.am.add_animal(Animal.Kind.MONKEY, w.nav.cell_to_world(Vector2i(70, 64)))
	w.am.throw_animal(b, Vector3(0.0, 6.0, 3.0), 1000)
	_run(w, 3.0)
	check(b.is_corpse() and not b.drowned, "a lethal fall: it lies dead where it stopped")
	_free(w)


func test_it_tumbles_down_a_steep_slope_and_stops_on_flat_ground() -> void:
	var td: TerrainData = _flat()
	for z in range(td.size + 1):
		for x in range(40, 61):
			td.set_vertex_height(x, z, 5.0 + float(x - 40) * 0.9)   # steep: 0.9 m per metre
		for x in range(61, td.size + 1):
			td.set_vertex_height(x, z, 5.0 + 20.0 * 0.9)
	var w: Dictionary = _world(td)
	var a: Animal = w.am.add_animal(Animal.Kind.DEER, Vector3(55.5, td.get_height(55.5, 64.5), 64.5))
	w.am.start_roll(a, Vector3(0.0, 0.0, 1.0))
	check(a.state == Animal.State.ROLL and a.anim_name() == Animal.ANIM_ROLL, "it tumbles (sheet roll)")
	_run(w, 0.5)
	check(a.roll_dir.x < -0.9, "down the fall line")
	_run(w, 6.0)
	check(a.state != Animal.State.ROLL and a.position.x < 41.0, "it rolled off the slope and got up below it")
	check(a.health < Balance.ANIMAL_HP_DEER, "rolling hurt it (ROLL_DPS)")
	w.am.start_roll(a, Vector3(1.0, 0.0, 0.0))
	w.am.start_roll(a, Vector3(1.0, 0.0, 0.0), 1.0)
	check(is_equal_approx(a.roll_min, 1.0), "hit again while rolling, the roll is extended")
	_free(w)


func test_water_drowns_and_the_rim_swallows() -> void:
	var td: TerrainData = _flat()
	for z in range(td.size + 1):
		for x in range(70, td.size + 1):
			td.set_vertex_height(x, z, 0.5)   # the sea from x = 70 on
	var w: Dictionary = _world(td)
	var removed: Array = []
	w.am.animal_removed.connect(func(a: Animal) -> void: removed.append(a))
	var a: Animal = w.am.add_animal(Animal.Kind.STAG, w.nav.cell_to_world(Vector2i(66, 64)))
	w.am.throw_animal(a, Vector3(6.0, 6.0, 0.0))
	_run(w, 1.0)
	check(a.is_corpse() and a.drowned and a.corpse_time >= Balance.CORPSE_DURATION, "into the sea: it drowns and sinks at once")
	_run(w, Balance.CORPSE_SINK_DURATION + 0.1)
	check(removed.has(a), "and is gone when it has sunk")
	var rim: Animal = w.am.add_animal(Animal.Kind.MONKEY, w.nav.cell_to_world(Vector2i(64, 3)))
	w.am.throw_animal(rim, Vector3(0.0, 4.0, -14.0))
	_run(w, 2.0)
	check(removed.has(rim) and not w.am.animals.has(rim), "over the rim: it falls into space, no corpse")
	_free(w)


func test_tumbling_and_dead_animals_bear_no_young() -> void:
	var w: Dictionary = _world()
	_grove(w)
	var h: int = _deer_herd(w, 2)
	w.am.fixed_capacity = 10
	w.am.throw_animal(w.am.herds[h][0], Vector3(0.0, 5.0, 0.0))
	check(w.am.birth_mother(h) == null, "no young while one of the herd is in the air")
	_run(w, 4.0)
	for b: Animal in w.am.herds[h]:
		b.state = Animal.State.GRAZE
	w.am.hurt(w.am.herds[h][2], 1000)
	check((w.am.herds[h] as Array).size() == 2 and w.am.birth_mother(h) != null,
		"the dead leave the herd; two grown animals left may still have a young one")
	_free(w)


# --- Save game -------------------------------------------------------------------------------

func test_saved_and_loaded_animals_go_on_alike() -> void:
	var w: Dictionary = _world()
	_grove(w)
	w.am.spawn_herds(3)
	w.am.fixed_capacity = 40
	_run(w, 20.0)
	var feeding: Animal = w.am.start_feeding(0)
	_run(w, 3.0)   # saved on her way to the tree or while she eats
	var last_herd: Array = w.am.herds[w.am.herds.size() - 1]
	var hunter_at: Vector3 = (last_herd[0] as Animal).position + Vector3(4.0, 0.0, 0.0)
	w.um.spawn_unit(BRAVE_SCENE, 1, hunter_at)
	_run(w, 1.0)
	var last_a: Animal = last_herd[0] as Animal
	var harmed: Array[Animal] = [
		w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(30, 90))),
		w.am.add_animal(Animal.Kind.MONKEY, w.nav.cell_to_world(Vector2i(34, 90))),
		w.am.add_animal(Animal.Kind.STAG, w.nav.cell_to_world(Vector2i(38, 90))),
		w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(42, 90)))]
	w.am.throw_animal(harmed[0], Vector3(2.0, 8.0, 0.0), 5)
	w.am.start_roll(harmed[1], Vector3(1.0, 0.0, 0.0), 2.0)
	w.am.hurt(harmed[2], 1000)
	w.am.ignite(harmed[3], harmed[3].position + Vector3(0.0, 0.0, 2.0), null, false)
	_run(w, 0.3)
	check(last_a != null and harmed[0].state == Animal.State.FLY and harmed[1].state == Animal.State.ROLL
		and harmed[2].is_corpse() and harmed[3].is_burning(), "setup: one flies, one rolls, one lies dead, one burns")
	var saved: Dictionary = w.am.save_state()
	var w2: Dictionary = _world()
	_grove(w2)
	w2.um.spawn_unit(BRAVE_SCENE, 1, hunter_at)   # the same hunter (units do not tick here)
	w2.am.load_state(saved)
	check(var_to_str(w2.am.save_state()) == var_to_str(saved), "the loaded animals are the saved ones")
	var tired: bool = false
	for e: Dictionary in saved["animals"]:
		tired = tired or float(e["exhausted"]) > 0.0 or float(e["sprint"]) < Balance.ANIMAL_SPRINT_TIME
	check(tired, "the save carries sprint and exhaustion (the hunted herd ran)")
	check(feeding != null and feeding.state == Animal.State.FEED, "setup: one mother feeds while saved")
	var fed_back: bool = false
	for a: Animal in w2.am.animals:
		fed_back = fed_back or (a.id == feeding.id and a.state == Animal.State.FEED
			and a.feed_tree != null and a.feed_tree.position == feeding.feed_tree.position)
	check(fed_back, "she still feeds at the same tree after loading")
	check(w2.am.animals.size() == w.am.animals.size() and w2.am.herds.size() == w.am.herds.size(),
		"every animal and herd is back")
	var bodies: bool = true
	for a: Animal in w2.am.animals:
		bodies = bodies and (a.body == null if a.is_corpse() else a.body != null and a.body.position == a.position)
	check(bodies, "with their click bodies (corpses have none)")
	for i in range(int(60.0 / DT)):
		w.am.tick(DT)
		w2.am.tick(DT)
	var a1: Dictionary = w.am.save_state()
	var a2: Dictionary = w2.am.save_state()
	check(var_to_str(a1) == var_to_str(a2), "and live on exactly alike (generator state saved)")
	var lines: PackedStringArray = GameSnapshot.fingerprint({"animals": saved})
	var animal_lines: int = 0
	for line in lines:
		if line.begins_with("animal "):
			animal_lines += 1
	check(animal_lines == saved["animals"].size(), "the save game's fingerprint covers every animal")
	_free(w2)
	_free(w)
